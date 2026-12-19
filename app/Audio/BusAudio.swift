import AVFoundation
import QuartzCore
import os.signpost
import Foundation
import CoreFoundation

/// Producers can post before the audio thread has started. A single wake
/// drains each burst in FIFO order, outside the lock and on the owning loop.
private final class AudioMailbox {
    private let lock = NSLock()
    private let notifier = DispatchQueue(label: "Seat Swarm Audio Wake", qos: .userInteractive)
    private var owner: CFRunLoop?
    private var pending: [() -> Void] = []
    private var scheduled = false

    func attach(_ loop: CFRunLoop) {
        lock.lock()
        owner = loop
        scheduleAndUnlock()
    }

    func post(_ action: @escaping () -> Void) {
        lock.lock()
        pending.append(action)
        scheduleAndUnlock()
    }

    private func scheduleAndUnlock() {
        guard !scheduled, !pending.isEmpty, owner != nil else {
            lock.unlock()
            return
        }
        scheduled = true
        lock.unlock()
        // Installing a block may contend with the player's own run loop.
        // Producers only append and signal. One asynchronous task per burst
        // owns both Core Foundation calls, never a lock shared with play.
        notifier.async { [self] in wakeOwner() }
    }

    private func wakeOwner() {
        lock.lock()
        let current = owner
        lock.unlock()
        guard let loop = current else { return }
        #if canImport(Darwin)
            let mode = RunLoop.Mode.default.rawValue as CFString
        #else
            let mode = kCFRunLoopDefaultMode
        #endif
        CFRunLoopPerformBlock(loop, mode) { [self] in
            lock.lock()
            let batch = pending
            pending = []
            lock.unlock()
            for action in batch { action() }
            // Commands enqueued during delivery get their own turn. Never
            // reenter the allocator if a player runs a nested event loop.
            lock.lock()
            scheduled = false
            scheduleAndUnlock()
        }
        CFRunLoopWakeUp(loop)
    }
}

/// Predict only when to sample. The player still decides whether a loop
/// occurred. A midpoint sample also covers a bookmark near the first beat.
private struct LoopProbe {
    private var next: TimeInterval = 0

    mutating func arm(now: TimeInterval, position: TimeInterval, duration: TimeInterval) {
        next = now + max(0, min(duration / 2, duration - position - 1))
    }

    func due(_ now: TimeInterval) -> Bool { now >= next }
}

/// Audio runs on a dedicated thread with a run loop
/// so player delegates and delayed fade cleanup can run between commands.
private final class AudioTask: NSObject {
    private static let mailbox = AudioMailbox()
    private static let thread: Thread = {
        let thread = Thread {
            let loop = RunLoop.current
            let keepAlive = Port()
            loop.add(keepAlive, forMode: .default)
            AudioTask.mailbox.attach(CFRunLoopGetCurrent())
            while !Thread.current.isCancelled {
                autoreleasepool { _ = loop.run(mode: .default, before: .distantFuture) }
            }
        }
        thread.name = "Seat Swarm Audio"
        thread.qualityOfService = .userInteractive
        thread.start()
        return thread
    }()

    private let action: () -> Void

    init(_ action: @escaping () -> Void) {
        self.action = action
        super.init()
    }

    @objc private func runCommand() { action() }

    func submit() {
        _ = Self.thread
        Self.mailbox.post(action)
    }

    func afterFade(_ delay: TimeInterval = 0.42) {
        perform(#selector(runCommand), with: nil, afterDelay: delay)
    }
}

/// Commands keep their order. Only the continuous room mix can be replaced.
/// AVAudioPlayer and the allocator stay on the audio thread.
final class BusAudio {
    private let playback: AudioPlayback
    private let latest = LatestSnapshot<State>()
    private var inFrame = false
    private var landing: [(AudioPlayback) -> Void]?
    private var signaled: WorldCue?
    private var lastWarning: Change?
    var outputIsZero: Bool { AVAudioSession.sharedInstance().outputVolume == 0 }

    init(duckDb: Float = Float(Ride.duckDb), maxCues: Int = Ride.maxCues) {
        playback = AudioPlayback(duckDb: duckDb, maxCues: maxCues)
    }

    private func send(_ action: @escaping (AudioPlayback) -> Void) {
        let span = ClarityTiming.begin("audio")
        post(action)
        span.end()
    }

    private func post(_ action: @escaping (AudioPlayback) -> Void) {
        if landing != nil {
            landing?.append(action)
        } else {
            AudioTask { [playback] in action(playback) }.submit()
        }
    }

    // One landing can trigger a call, rule, swell, cadence, door and ticket
    // stamp in the same update. Retain every request and its original time.
    func beginFrame() { inFrame = true }

    func finishFrame() {
        inFrame = false
        guard let actions = landing else { return }
        landing = nil
        send { $0.renderLanding(actions) }
    }

    func afterPreparation(_ action: @escaping @MainActor () -> Void) {
        send { _ in DispatchQueue.main.async { action() } }
    }

    func configure(sound: Bool, music: Bool) { send { $0.configure(sound: sound, music: music) } }

    func story(_ page: AppScreen, next: Venue?) {
        latest.clear()
        send { $0.story(page, next: next) }
    }

    func enter(_ next: Venue?) {
        latest.clear()
        signaled = nil
        lastWarning = nil
        send { $0.enter(next) }
    }

    func start() { send { $0.start() } }

    func pause() {
        latest.clear()
        send { $0.pause() }
    }

    func skipCadence() { send { $0.skipCadence() } }

    func resolve() {
        let start = CACurrentMediaTime()
        send { $0.resolve(requestedAt: start) }
    }

    func setHappy(_ value: Bool) {
        let start = CACurrentMediaTime()
        send { $0.setHappy(value, requestedAt: start) }
    }

    func observe(_ room: State) {
        let span = ClarityTiming.begin("audio")
        defer { span.end() }
        // Keep single-tick edges independent of a replaceable level sample.
        if let landed = room.lastCommits.first?.mover, room.concern(landed) == nil {
            let name = AudioPlayback.passengers[landed.rawValue]
            let mood: CallRotation.Mood = room.happy ? .delighted : .content
            cue(name, mood: mood)
        }
        let upcoming = room.upcomingCue
        if let upcoming, signaled != upcoming {
            let side = room.upcoming?.side
            var pan: Float = 0
            if side == .left || room.warning == .sunLeft || room.warning == .frontNoise { pan = -0.72 }
            if side == .right || room.warning == .sunRight || room.warning == .rearNoise { pan = 0.72 }
            if room.warning?.isTransit == true { pan = 0.86 }
            cue("cue-" + upcoming.rawValue, pan: pan)
        } else if upcoming == nil && room.warning != nil && lastWarning == nil {
            cue(room.warning?.isTransit == true ? "door" : "breeze")
        }
        lastWarning = room.warning
        signaled = upcoming
        guard
            room.tick == 1 || room.tick.isMultiple(of: 12) || room.tick.isMultiple(of: 30)
                || room.disruption || !room.lastCommits.isEmpty
        else { return }
        let handoff = ClarityTiming.begin("Snapshot handoff")
        defer { handoff.end() }
        guard let token = latest.offer(room) else { return }
        post { [latest] playback in
            if let current = latest.take(token) { playback.observe(current) }
        }
    }

    func land(since landedAt: Double, winning: Bool) {
        ClarityTiming.record("landRequest", since: landedAt)
        if winning && inFrame && landing == nil { landing = [] }
        cue("land")
    }

    func cue(
        _ name: String, pan: Float? = nil, mood: CallRotation.Mood? = nil, accent: AudioMood? = nil
    ) {
        let request = CACurrentMediaTime()
        send { $0.cue(name, requestedAt: request, pan: pan, mood: mood, accent: accent) }
    }

    func chain(_ count: Int) {
        guard count >= 2 else { return }
        cue("chain" + String(min(count, 8)), accent: AudioMood.chain(count))
    }

    func signsSatisfied(_ count: Int) {
        guard count > 0 else { return }
        cue(count >= 3 ? "ruleChord" : "ruleTick")
    }
}

/// The allocator still makes each admission in FIFO order. A voice that
/// loses its slot in this same update never has to start and immediately
/// pause its decoder. Nil denotes the independent score cadence.
private struct LandingOutput {
    private var starts: [(name: String?, play: () -> Void)] = []

    mutating func stage(_ name: String?, _ action: @escaping () -> Void) {
        starts.append((name, action))
    }

    mutating func preempt(_ name: String) -> Bool {
        guard let index = starts.firstIndex(where: { $0.name == name }) else { return false }
        starts.remove(at: index)
        return true
    }

    func play() {
        for start in starts { start.play() }
    }
}

/// All stems start on one hardware clock. Audio only observes the simulation.
/// In particular a relaxed ride or fast forward does not change musical tempo.
private final class AudioPlayback: NSObject, AVAudioPlayerDelegate {
    private static let trace = OSLog(subsystem: "SeatSwarm", category: .pointsOfInterest)
    static let passengers = [
        "cat", "owl", "parrot", "skunk", "bunny", "duckling", "parentDuck", "dog",
    ]
    private static let foley = ["lift", "land", "door", "happy", "breeze", "ruleTick", "ruleChord", "stamp"]
    private static let folder = "Assets/Sound/Drive"
    private static let leadLevels: [Float] = [0.42, 0.61, 0.28]
    private var mixer: VoiceAllocator
    private var landing: LandingOutput?
    private let session = AVAudioSession.sharedInstance()
    private var venue: Venue?
    private var theme = "opening"
    private var base: AVAudioPlayer?
    private var color: AVAudioPlayer?
    private var joy: AVAudioPlayer?
    private var ambience: AVAudioPlayer?
    private var cadence: AVAudioPlayer?
    private var retiring: [AVAudioPlayer] = []
    private var effectsEnabled = true
    private var musicEnabled = true
    private var voices: [String: AVAudioPlayer] = [:]
    private var banks: [String: [AVAudioPlayer?]] = [:]
    private var moods: [String: CallRotation.Mood] = [:]
    private var calls = CallRotation()
    private var active = false
    private var audible = false
    private var ducked = false
    private var phrase = MusicPhrase()
    private var releaseFade: AudioTask?
    private var share: Float = 0
    private var variation = 0
    private var lastBeat: TimeInterval = 0
    private var clock = LoopProbe()
    private var playheads: [String: (offset: TimeInterval, variation: Int)] = [:]

    init(duckDb: Float = Float(Ride.duckDb), maxCues: Int = Ride.maxCues) {
        mixer = VoiceAllocator(limit: maxCues, decibels: Int(duckDb))
        super.init()
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(interrupted(_:)),
            name: AVAudioSession.interruptionNotification, object: session)
        center.addObserver(
            self, selector: #selector(reset(_:)),
            name: AVAudioSession.mediaServicesWereResetNotification, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func buildPlayer(_ create: () throws -> AVAudioPlayer) -> AVAudioPlayer? {
        let start = CACurrentMediaTime()
        if ClarityTiming.isPlaying { ClarityTiming.count("playersDuringPlay") }
        defer { ClarityTiming.record("playerWork", since: start) }
        return try? create()
    }

    private func load(_ name: String, _ ext: String = "m4a", _ folder: String = AudioPlayback.folder)
        -> AVAudioPlayer?
    {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: folder) else {
            return nil
        }
        return buildPlayer { try AVAudioPlayer(contentsOf: url) }
    }

    /// One small bank per rider. Each entry holds a UInt32 little-endian length
    /// and one complete AAC/ADTS utterance, in mood order with four takes each.
    private func bank(_ name: String) -> [Data] {
        guard
            let url = Bundle.main.url(forResource: name, withExtension: "calls", subdirectory: Self.folder),
            let data = try? Data(contentsOf: url)
        else { return [] }
        var clips: [Data] = []
        var offset = 0
        while clips.count < 16 {
            guard offset + 4 <= data.count else { return [] }
            var count = 0
            for byte in 0..<4 { count |= Int(data[offset + byte]) << (8 * byte) }
            offset += 4
            guard count > 0, offset + count <= data.count else { return [] }
            clips.append(data.subdata(in: offset..<(offset + count)))
            offset += count
        }
        return offset == data.count ? clips : []
    }

    private func prepareCues() {
        guard voices.isEmpty else { return }
        let span = ClarityTiming.begin("Audio pool")
        defer { span.end() }
        // The same eight riders appear across all venues. Keep their fixed
        // 4 moods × 4 takes resident across resets, including the WAV fallback.
        for name in Self.passengers {
            let clips = bank(name)
            var fallback: AVAudioPlayer?
            banks[name] = (0..<16).map { index -> AVAudioPlayer? in
                var player: AVAudioPlayer?
                if clips.indices.contains(index) {
                    player = buildPlayer { try AVAudioPlayer(data: clips[index]) }
                }
                if player == nil, let fallback { return fallback }
                let call = player ?? load(name, "wav", "Assets/Sound")
                if player == nil { fallback = call }
                call?.delegate = self
                call?.volume = 0.82
                call?.prepareToPlay()
                return call
            }
        }
        for name in ["hmm"] + (2...8).map({ "chain" + String($0) }) {
            if let effect = load(name, "wav", "Assets/Sound/Six") {
                if name == "hmm" { effect.volume = 0.12 }
                effect.delegate = self
                effect.prepareToPlay()
                voices[name] = effect
            }
        }
        for name in Self.foley + WorldCue.allCases.map({ "cue-" + $0.rawValue }) {
            let player = name.hasPrefix("cue-") ? load(name) : load(name, "wav", "Assets/Sound")
            guard let sound = player else { continue }
            sound.delegate = self
            sound.volume = 0.82
            sound.prepareToPlay()
            voices[name] = sound
        }
    }

    func configure(sound: Bool, music: Bool) {
        guard sound != effectsEnabled || music != musicEnabled else { return }
        effectsEnabled = sound
        musicEnabled = music
        if !sound { clearCues() }
        if !music {
            accent(.calm)
            skipCadence()
        }
        finishFade()
        if audible { mix(fade: 0.12) }
    }

    func story(_ page: AppScreen, next: Venue?) {
        switch page {
        case .opening:
            select(nil, name: "firstBus")
        case .menu where EndingKind(rawValue: theme) != nil:
            // Let a 45 or 60 second finale carry on after the postcard.
            return
        case .ending(let kind):
            select(nil, name: kind.rawValue)
        case .transition:
            select(nil, name: "sting-" + (next ?? .bus).rawValue)
        default:
            select(nil, name: "base-bus")
        }
    }

    func enter(_ next: Venue?) {
        // A restart can keep the same four players and the same bookmark.
        let reset = accent(.calm)
        skipCadence()
        if reset && audible && next == venue { mix(fade: 0.34) }
        prepareCues()
        select(next, name: next.map { "base-" + $0.rawValue } ?? "opening")
        // A stage may be entered while paused. The preparation barrier must
        // include its stems even when start() is still queued.
        if !audible { prepareScore() }
    }

    private var stems: [AVAudioPlayer] { [base, color, joy, ambience].compactMap { $0 } }

    // The menu shares the bus clock. Its lead, joy and air start muted on
    // that same downbeat, ready to fade in without a seek on boarding.
    private var scoreVenue: Venue? { theme == "base-bus" ? .bus : venue }

    private func select(_ next: Venue?, name: String) {
        guard name != theme || next != venue else { return }
        let sameBed = name == theme
        if !sameBed, let venue = scoreVenue, let base {
            playheads[venue.rawValue] = (base.currentTime, variation)
        }
        venue = next
        theme = name
        accent(.calm)
        _ = mixer.settle(false)
        share = 0
        clearCues()
        if sameBed {
            skipCadence()
            if audible { mix(fade: 0.38) }
            return
        }
        variation = 0
        lastBeat = 0
        finishFade()
        if audible {
            retiring = stems
            for previous in retiring {
                previous.setVolume(0, fadeDuration: 0.38)
                AudioTask { [weak self, weak previous] in
                    guard let self, let previous else { return }
                    previous.stop()
                    self.retiring.removeAll { $0 === previous }
                }.afterFade()
            }
        }
        base = nil
        color = nil
        joy = nil
        ambience = nil
        cadence = nil
        if audible { playScore() }
    }

    /// First visits open with a four-bar phrase. The crossing quotes its
    /// first two bars. Later visits resume the score from the bookmark.
    private static func entryBar(_ venue: Venue) -> Int {
        switch venue {
        case .bus: return 0
        case .cafe: return 4
        case .theater: return 16
        case .wedding: return 24
        case .ferry: return 32
        case .concert: return 12
        }
    }

    private func prepareScore() {
        if base == nil {
            base = load(theme == "firstBus" ? "opening" : theme)
            if theme == "firstBus" { color = load("sting-bus") }
            if let venue = scoreVenue {
                color = load("color-" + venue.rawValue)
                if BuildOptions.completion {
                    cadence = load("sting-" + venue.rawValue)
                    cadence?.prepareToPlay()
                }
                joy = load("joy")
                ambience = load("air-" + venue.rawValue, "m4a", "Assets/Sound")
                if let bookmark = playheads[venue.rawValue] {
                    base?.currentTime = bookmark.offset
                    variation = bookmark.variation
                } else {
                    base?.currentTime = TimeInterval(Self.entryBar(venue) * 2)
                }
            }
            for loop in stems {
                let sting = theme.hasPrefix("sting-") || (theme == "firstBus" && loop === color)
                loop.numberOfLoops = sting ? 0 : -1
                loop.volume = 0
                loop.prepareToPlay()
            }
        }
    }

    private func playScore() {
        os_signpost(.begin, log: Self.trace, name: "Music and crossing sting")
        defer { os_signpost(.end, log: Self.trace, name: "Music and crossing sting") }
        prepareScore()
        guard let base else { return }
        let offset = base.currentTime
        lastBeat = offset
        clock.arm(now: CACurrentMediaTime(), position: offset, duration: base.duration)
        color?.currentTime = offset
        joy?.currentTime = offset
        let downbeat = base.deviceCurrentTime + 0.06
        for loop in stems { loop.play(atTime: downbeat) }
        mix(fade: 0.38)
    }

    private func finishFade() {
        for old in retiring { old.stop() }
        retiring.removeAll()
    }

    func start() {
        active = true
        guard !audible else { return }
        do {
            try session.setCategory(.ambient)
            try session.setActive(true)
        } catch {
            return
        }
        audible = true
        playScore()
        prepareCues()
    }

    func pause() {
        active = false
        stopPlayback()
        try? session.setActive(false)
    }

    private func stopPlayback() {
        audible = false
        accent(.calm)
        skipCadence()
        for player in stems {
            player.pause()
            player.volume = 0
        }
        finishFade()
        clearCues()
    }

    private func clearCues() {
        for cue in mixer.active { voices[cue.name]?.pause() }
        mixer.silence()
        ducked = false
    }

    @objc private func interrupted(_ note: Notification) {
        AudioTask { [weak self] in self?.handleInterruption(note) }.submit()
    }

    private func handleInterruption(_ note: Notification) {
        guard
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: raw)
        else { return }
        switch type {
        case .began:
            stopPlayback()
        case .ended:
            let options = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            if active && AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume) {
                start()
            }
        @unknown default:
            break
        }
    }

    @objc private func reset(_ note: Notification) {
        AudioTask { [weak self] in self?.resetPlayers() }.submit()
    }

    private func resetPlayers() {
        stopPlayback()
        base = nil
        color = nil
        joy = nil
        ambience = nil
        cadence = nil
        voices.removeAll()
        banks.removeAll()
        if active { start() }
    }

    func skipCadence() {
        if cadence?.isPlaying == true { cadence?.pause() }
        if phrase.mood == .finale {
            accent(.calm)
            if audible { mix(fade: 0.34) }
        }
    }

    /// Results pause SpriteKit while the music keeps playing. Schedule one
    /// release on the existing audio loop, independent of room snapshots.
    @discardableResult
    private func accent(_ mood: AudioMood, at now: TimeInterval = CACurrentMediaTime()) -> Bool {
        let changed = phrase.start(mood, at: now)
        guard phrase.mood == mood else { return false }
        if let releaseFade {
            NSObject.cancelPreviousPerformRequests(withTarget: releaseFade)
            self.releaseFade = nil
        }
        guard mood != .calm else { return changed }
        let deadline = phrase.release
        let fade = AudioTask { [weak self] in
            guard let self, self.phrase.release == deadline, self.phrase.expire(at: deadline) else { return }
            self.releaseFade = nil
            if audible { mix(fade: 0.34) }
        }
        releaseFade = fade
        fade.afterFade(deadline - now)
        return changed
    }

    /// Resolve the four-bar theme with the tail of its own crossing motif.
    /// No I/O, fades or animations have to finish before another move.
    func resolve(requestedAt: Double) {
        ClarityTiming.record("audioWait", since: requestedAt, cue: "resolve")
        guard audible, musicEnabled, let cadence else { return }
        if landing != nil {
            landing?.stage(nil) { [self] in playCadence(cadence) }
        } else {
            playCadence(cadence)
        }
    }

    private func playCadence(_ cadence: AVAudioPlayer) {
        let span = ClarityTiming.begin("Venue cadence")
        defer { span.end() }
        os_signpost(.begin, log: Self.trace, name: "Venue cadence")
        defer { os_signpost(.end, log: Self.trace, name: "Venue cadence") }
        accent(.finale)
        mix(fade: 0.18)
        cadence.volume = StemMix.cadence * pow(Float(10), Float(mixer.attenuation) / 20)
        cadence.currentTime = max(0, cadence.duration - 1.2)
        cadence.play()
    }

    func setHappy(_ value: Bool, requestedAt: Double) {
        if mixer.settle(value) { cue("happy", requestedAt: requestedAt) }
    }

    func observe(_ room: State) {
        guard audible, venue != nil else { return }
        let span = ClarityTiming.begin("Room mix")
        defer { span.end() }
        let now = CACurrentMediaTime()
        if let base, clock.due(now) {
            let probe = ClarityTiming.begin("Score clock")
            let beat = base.currentTime
            clock.arm(now: now, position: beat, duration: base.duration)
            probe.end()
            if beat + 1 < lastBeat {
                os_signpost(.begin, log: Self.trace, name: "Music loop")
                defer { os_signpost(.end, log: Self.trace, name: "Music loop") }
                variation = (variation + 1) % Self.leadLevels.count
                mix(fade: 1.6)
            }
            lastBeat = beat
        }
        var seated = 0
        var comfortable = 0
        for rider in room.stage.cast where room.seating.seat(of: rider) != nil {
            seated += 1
            let feeling = room.satisfaction(rider)
            if feeling >= Ride.content { comfortable += 1 }
            let name = Self.passengers[rider.rawValue]
            if room.concern(rider) == nil {
                moods[name] = room.happy ? .delighted : .content
            } else {
                moods[name] = feeling < Ride.upset ? .upset : .uneasy
            }
        }
        let fraction = Float(comfortable) / Float(max(1, seated))
        if fraction != share {
            share = fraction
            mix(fade: 0.8)
        }
    }

    /// Constant-power stem balance. Alternate the lead on successive laps of the
    /// 48-bar score. The joy layer responds continuously to rider comfort.
    private func mix(fade: TimeInterval) {
        let span = ClarityTiming.begin("Stem mix")
        defer { span.end() }
        // A change of room colour or comfort cannot extend an in-flight duck.
        let bedOnly = venue == nil && theme == "base-bus"
        let attack = TimeInterval(VoiceAllocator.attackMilliseconds) / 1000
        let fade = mixer.attenuation < 0 ? min(fade, attack) : fade
        let underlay = pow(Float(10), Float(mixer.attenuation) / 20)
        let music: Float = musicEnabled ? underlay : 0
        let gain: Float = theme == "firstBus" ? 0.18 : Self.leadLevels[variation]
        let levels = StemMix(
            mood: phrase.mood, lead: bedOnly || color == nil ? nil : gain,
            comfort: bedOnly || joy == nil ? nil : share,
            music: music)
        switch phrase.mood {
        case .calm: ClarityTiming.count("mixCalm")
        case .ripple: ClarityTiming.count("mixRipple")
        case .finale: ClarityTiming.count("mixFinale")
        }
        if ducked { ClarityTiming.count("mixDucked") }
        if !levels.power.isFinite || levels.power > music * music + 0.000001 || (ducked && fade > attack) {
            ClarityTiming.count("mixUnsafe")
        }
        base?.setVolume(levels.base, fadeDuration: fade)
        if cadence?.isPlaying == true {
            cadence?.setVolume(levels.sting, fadeDuration: fade)
        }
        color?.setVolume(levels.color, fadeDuration: fade)
        joy?.setVolume(levels.joy, fadeDuration: fade)
        ambience?.setVolume(effectsEnabled && !bedOnly ? underlay : 0, fadeDuration: fade)
        let callActive = mixer.active.contains { Self.passengers.contains($0.name) }
        for cue in mixer.active where cue.name.hasPrefix("chain") {
            voices[cue.name]?.setVolume(callActive ? 0.38 : 0.8, fadeDuration: min(attack, fade))
        }
        for cue in mixer.active where cue.name.hasPrefix("cue-") {
            voices[cue.name]?.setVolume(0.82 * underlay, fadeDuration: fade)
        }
    }

    func cue(
        _ name: String, requestedAt: Double, pan: Float? = nil, mood: CallRotation.Mood? = nil,
        accent: AudioMood? = nil
    ) {
        let arrival = CACurrentMediaTime()
        ClarityTiming.record("audioWait", since: requestedAt, cue: name)
        if CueDeadline.stale(name, requestedAt: requestedAt, now: arrival) {
            ClarityTiming.count("staleCues")
            return
        }
        guard audible else { return }
        let swell = musicEnabled && venue != nil && accent == .ripple && self.accent(.ripple, at: arrival)
        guard effectsEnabled, voices[name] != nil || banks[name] != nil else {
            if swell { mix(fade: 0.18) }
            return
        }
        if let pan { voices[name]?.pan = pan }
        if let mood { moods[name] = mood }
        let request: VoiceAllocator.Cue
        switch name {
        case "ruleTick", "ruleChord", "stamp", "hmm": request = .stamp(name)
        case _ where name.hasPrefix("chain"): request = .stamp(name)
        case "happy": request = .swell
        case "door": request = .world(name)
        default:
            if banks[name] != nil {
                request = .rider(name)
            } else {
                request = name.hasPrefix("cue-") ? .world(name) : .foley(name)
            }
        }
        // A preempted take keeps its prepared buffers. fillVoices rewinds
        // it on reuse. Stopping it here forces a new decoder start in play.
        if let old = mixer.enqueue(request) {
            if landing?.preempt(old) != true {
                let span = ClarityTiming.begin("Cue preemption")
                voices[old]?.pause()
                span.end(cue: old)
            } else {
                ClarityTiming.count("preemptedBeforeStart")
            }
        }
        fillVoices(swell: swell)
    }

    func renderLanding(_ actions: [(AudioPlayback) -> Void]) {
        let span = ClarityTiming.begin("Landing audio")
        defer { span.end() }
        landing = LandingOutput()
        for action in actions { action(self) }
        guard let output = landing else { return }
        landing = nil
        output.play()
        // A failed player start frees its slot immediately.
        if mixer.active.count < mixer.capacity { fillVoices() }
    }

    private func startVoice(_ name: String, _ sound: AVAudioPlayer) {
        let span = ClarityTiming.begin("Cue start")
        if sound.currentTime != 0 { sound.currentTime = 0 }
        if !sound.play() { mixer.finish(name) }
        span.end(cue: name)
    }

    private func fillVoices(swell: Bool = false) {
        os_signpost(.begin, log: Self.trace, name: "Rider calls and stamps")
        defer { os_signpost(.end, log: Self.trace, name: "Rider calls and stamps") }
        while let request = mixer.start() {
            let name = request.name
            if let pool = banks[name] {
                guard
                    let take = calls.take(
                        name, mood: moods[name] ?? .uneasy, now: ProcessInfo.processInfo.systemUptime)
                else {
                    mixer.finish(name)
                    continue
                }
                voices[name] = pool[take]
            }
            guard let sound = voices[name] else {
                mixer.finish(name)
                continue
            }
            if name.hasPrefix("chain") {
                let speaking = mixer.active.contains { Self.passengers.contains($0.name) }
                sound.volume = speaking ? 0.38 : 0.8
            } else if name.hasPrefix("cue-") {
                sound.volume = 0.82 * pow(Float(10), Float(mixer.attenuation) / 20)
            }
            // A freshly prepared player is already at the first sample.
            let span = ClarityTiming.begin("Cue admission")
            if landing != nil {
                landing?.stage(name) { [self] in startVoice(name, sound) }
            } else {
                startVoice(name, sound)
            }
            span.end()
        }
        let pressing = mixer.attenuation < 0
        if pressing != ducked {
            ducked = pressing
            if pressing {
                ClarityTiming.count("duckAttack")
            } else {
                ClarityTiming.count("duckRelease")
            }
            mix(fade: pressing ? TimeInterval(VoiceAllocator.attackMilliseconds) / 1000 : 0.34)
        } else if swell {
            mix(fade: 0.18)
        } else if mixer.active.contains(where: { $0.name.hasPrefix("chain") }) {
            let speaking = mixer.active.contains { Self.passengers.contains($0.name) }
            for cue in mixer.active where cue.name.hasPrefix("chain") {
                voices[cue.name]?.setVolume(speaking ? 0.38 : 0.8, fadeDuration: 0.04)
            }
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        AudioTask { [weak self] in self?.retire(player) }.submit()
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        AudioTask { [weak self] in self?.retire(player) }.submit()
    }

    private func retire(_ player: AVAudioPlayer) {
        guard audible, !player.isPlaying else { return }
        guard let request = mixer.active.first(where: { voices[$0.name] === player }) else { return }
        mixer.finish(request.name)
        // On completion AVAudioPlayer can release its playback resources.
        // Refill any already waiting voice before servicing the idle take.
        fillVoices()
        guard !player.isPlaying else { return }
        let span = ClarityTiming.begin("Cue recycle")
        player.currentTime = 0
        player.prepareToPlay()
        span.end()
    }
}
