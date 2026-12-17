import AVFoundation
import QuartzCore
import os.signpost
import Foundation

/// Audio runs on a dedicated thread with a run loop
/// so player delegates and delayed fade cleanup can run between commands.
private final class AudioTask: NSObject {
    private static let thread: Thread = {
        let thread = Thread {
            let loop = RunLoop.current
            let keepAlive = Port()
            loop.add(keepAlive, forMode: .default)
            while !Thread.current.isCancelled {
                autoreleasepool { _ = loop.run(mode: .default, before: .distantFuture) }
            }
        }
        thread.name = "Seat Swarm Audio"
        thread.qualityOfService = .userInitiated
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
        perform(#selector(runCommand), on: Self.thread, with: nil, waitUntilDone: false)
    }

    func afterFade() {
        perform(#selector(runCommand), with: nil, afterDelay: 0.42)
    }
}

/// Submit immutable snapshots in game order. The render thread never decodes a
/// call or waits for Core Audio. The player and allocator have one owner.
final class BusAudio {
    private let playback: AudioPlayback
    var outputIsZero: Bool { AVAudioSession.sharedInstance().outputVolume == 0 }

    init(duckDb: Float = Float(Ride.duckDb), maxCues: Int = Ride.maxCues) {
        playback = AudioPlayback(duckDb: duckDb, maxCues: maxCues)
    }

    private func send(_ action: @escaping (AudioPlayback) -> Void) {
        let start = CACurrentMediaTime()
        AudioTask { [playback] in
            ClarityTiming.record("audioWait", since: start)
            action(playback)
        }.submit()
        ClarityTiming.record("audio", since: start)
    }

    func configure(sound: Bool, music: Bool) { send { $0.configure(sound: sound, music: music) } }
    func story(_ page: AppScreen, next: Venue?) { send { $0.story(page, next: next) } }
    func enter(_ next: Venue?) { send { $0.enter(next) } }
    func start() { send { $0.start() } }
    func pause() { send { $0.pause() } }
    func skipCadence() { send { $0.skipCadence() } }
    func resolve() { send { $0.resolve() } }
    func setHappy(_ value: Bool) { send { $0.setHappy(value) } }
    func observe(_ room: State) { send { $0.observe(room) } }
    func cue(_ name: String) { send { $0.cue(name) } }
    func chain(_ count: Int) { send { $0.chain(count) } }
    func signsSatisfied(_ count: Int) { send { $0.signsSatisfied(count) } }
}

/// All stems start on one hardware clock. Audio only observes the simulation.
/// In particular a relaxed ride or fast forward does not change musical tempo.
private final class AudioPlayback: NSObject, AVAudioPlayerDelegate {
    private static let trace = OSLog(subsystem: "SeatSwarm", category: .pointsOfInterest)
    private static let passengers = [
        "cat", "owl", "parrot", "skunk", "bunny", "duckling", "parentDuck", "dog",
    ]
    private static let foley = ["lift", "land", "door", "happy", "breeze", "ruleTick", "ruleChord", "stamp"]
    private static let folder = "Assets/Sound/Drive"
    private static let leadLevels: [Float] = [0.42, 0.61, 0.28]
    private var mixer: VoiceAllocator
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
    private var banks: [String: [Data]] = [:]
    private var moods: [String: CallRotation.Mood] = [:]
    private var calls = CallRotation()
    private var active = false
    private var audible = false
    private var ducked = false
    private var share: Float = 0
    private var variation = 0
    private var lastBeat: TimeInterval = 0
    private var playheads: [String: (offset: TimeInterval, variation: Int)] = [:]
    private var signaled: WorldCue?
    private var lastWarning: Change?
    private var needsSample = true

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

    private func load(_ name: String, _ ext: String = "m4a", _ folder: String = AudioPlayback.folder)
        -> AVAudioPlayer?
    {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: folder) else {
            return nil
        }
        return try? AVAudioPlayer(contentsOf: url)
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
        for name in Self.passengers { banks[name] = bank(name) }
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
        if !music { skipCadence() }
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
            select(nil, name: "opening")
        }
    }

    func enter(_ next: Venue?) {
        skipCadence()
        needsSample = true
        signaled = nil
        lastWarning = nil
        select(next, name: next.map { "base-" + $0.rawValue } ?? "opening")
    }

    private var stems: [AVAudioPlayer] { [base, color, joy, ambience].compactMap { $0 } }

    private func select(_ next: Venue?, name: String) {
        guard name != theme || next != venue else { return }
        if let venue, let base { playheads[venue.rawValue] = (base.currentTime, variation) }
        venue = next
        theme = name
        _ = mixer.settle(false)
        share = 0
        variation = 0
        lastBeat = 0
        finishFade()
        clearCues()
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

    private func playScore() {
        os_signpost(.begin, log: Self.trace, name: "Music and crossing sting")
        defer { os_signpost(.end, log: Self.trace, name: "Music and crossing sting") }
        if base == nil {
            base = load(theme == "firstBus" ? "opening" : theme)
            if theme == "firstBus" { color = load("sting-bus") }
            if let venue {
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
        guard let base else { return }
        let offset = base.currentTime
        lastBeat = offset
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
        skipCadence()
        for player in stems {
            player.pause()
            player.volume = 0
        }
        finishFade()
        clearCues()
    }

    private func clearCues() {
        for cue in mixer.active { voices[cue.name]?.stop() }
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
        if active { start() }
    }

    func skipCadence() {
        if cadence?.isPlaying == true { cadence?.pause() }
    }

    /// Resolve the four-bar theme with the tail of its own crossing motif.
    /// No I/O, fades or animations have to finish before another move.
    func resolve() {
        guard audible, musicEnabled, let cadence else { return }
        os_signpost(.begin, log: Self.trace, name: "Venue cadence")
        defer { os_signpost(.end, log: Self.trace, name: "Venue cadence") }
        cadence.volume = 0.52 * pow(Float(10), Float(mixer.attenuation) / 20)
        cadence.currentTime = max(0, cadence.duration - 1.2)
        cadence.play()
    }

    func setHappy(_ value: Bool) {
        if mixer.settle(value) { cue("happy") }
    }

    func observe(_ room: State) {
        guard audible, venue != nil else { return }
        if room.tick.isMultiple(of: 30), let base {
            let beat = base.currentTime
            if beat + 1 < lastBeat {
                os_signpost(.begin, log: Self.trace, name: "Music loop")
                defer { os_signpost(.end, log: Self.trace, name: "Music loop") }
                variation = (variation + 1) % Self.leadLevels.count
                mix(fade: 1.6)
            }
            lastBeat = beat
        }
        if needsSample || room.disruption || !room.lastCommits.isEmpty || room.tick.isMultiple(of: 12) {
            needsSample = false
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
        if let landed = room.lastCommits.first?.mover, room.concern(landed) == nil {
            cue(Self.passengers[landed.rawValue])
        }
        let upcoming = room.upcomingCue
        if let upcoming, signaled != upcoming {
            let name = "cue-" + upcoming.rawValue
            let side = room.upcoming?.side
            var pan: Float = 0
            if side == .left || room.warning == .sunLeft || room.warning == .frontNoise { pan = -0.72 }
            if side == .right || room.warning == .sunRight || room.warning == .rearNoise { pan = 0.72 }
            if room.warning?.isTransit == true { pan = 0.86 }
            voices[name]?.pan = pan
            cue(name)
        } else if upcoming == nil && room.warning != nil && lastWarning == nil {
            cue(room.warning?.isTransit == true ? "door" : "breeze")
        }
        lastWarning = room.warning
        signaled = upcoming
    }

    /// Constant-power stem balance. Alternate the lead on successive laps of the
    /// 48-bar score. The joy layer responds continuously to rider comfort.
    private func mix(fade: TimeInterval) {
        // A change of room colour or comfort cannot extend an in-flight duck.
        let attack = TimeInterval(VoiceAllocator.attackMilliseconds) / 1000
        let fade = mixer.attenuation < 0 ? min(fade, attack) : fade
        let underlay = pow(Float(10), Float(mixer.attenuation) / 20)
        let music: Float = musicEnabled ? underlay : 0
        let gain: Float = theme == "firstBus" ? 0.18 : Self.leadLevels[variation]
        let lead: Float = color == nil ? 0 : gain
        let warmth: Float = joy == nil ? 0 : 0.48 * share
        let foundation = sqrt(max(0, 1 - lead * lead - warmth * warmth))
        base?.setVolume(foundation * music, fadeDuration: fade)
        if cadence?.isPlaying == true {
            cadence?.setVolume(0.52 * music, fadeDuration: fade)
        }
        color?.setVolume(lead * music, fadeDuration: fade)
        joy?.setVolume(warmth * music, fadeDuration: fade)
        ambience?.setVolume(effectsEnabled ? underlay : 0, fadeDuration: fade)
        let callActive = mixer.active.contains { Self.passengers.contains($0.name) }
        for cue in mixer.active where cue.name.hasPrefix("chain") {
            voices[cue.name]?.setVolume(callActive ? 0.38 : 0.8, fadeDuration: min(attack, fade))
        }
        for cue in mixer.active where cue.name.hasPrefix("cue-") {
            voices[cue.name]?.setVolume(0.82 * underlay, fadeDuration: fade)
        }
    }

    func chain(_ count: Int) {
        guard count >= 2 else { return }
        cue("chain" + String(min(count, 8)))
    }

    func signsSatisfied(_ count: Int) {
        guard count > 0 else { return }
        cue(count >= 3 ? "ruleChord" : "ruleTick")
    }

    func cue(_ name: String) {
        guard audible, effectsEnabled, voices[name] != nil || banks[name] != nil else { return }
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
        if let old = mixer.enqueue(request) { voices[old]?.stop() }
        fillVoices()
    }

    private func fillVoices() {
        let started = CACurrentMediaTime()
        defer { ClarityTiming.record("playerWork", since: started) }
        os_signpost(.begin, log: Self.trace, name: "Rider calls and stamps")
        defer { os_signpost(.end, log: Self.trace, name: "Rider calls and stamps") }
        while let request = mixer.start() {
            let name = request.name
            if let clips = banks[name] {
                guard
                    let take = calls.take(
                        name, mood: moods[name] ?? .uneasy, now: ProcessInfo.processInfo.systemUptime)
                else {
                    mixer.finish(name)
                    continue
                }
                var player: AVAudioPlayer?
                if clips.indices.contains(take) { player = try? AVAudioPlayer(data: clips[take]) }
                let call = player ?? load(name, "wav", "Assets/Sound")
                call?.delegate = self
                call?.volume = 0.82
                voices[name] = call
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
            if sound.currentTime != 0 { sound.currentTime = 0 }
            if !sound.play() { mixer.finish(name) }
        }
        let pressing = mixer.attenuation < 0
        if pressing != ducked {
            ducked = pressing
            mix(fade: pressing ? TimeInterval(VoiceAllocator.attackMilliseconds) / 1000 : 0.34)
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
        if request.name == "hmm" || request.name.hasPrefix("chain") {
            player.currentTime = 0
            player.prepareToPlay()
        }
        fillVoices()
    }
}
