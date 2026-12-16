import AVFoundation
import Foundation

/// All stems start on one hardware clock. Audio only observes the simulation.
/// In particular a relaxed ride or fast forward does not change musical tempo.
final class BusAudio: NSObject, AVAudioPlayerDelegate {
    private static let passengers = [
        "cat", "owl", "parrot", "skunk", "bunny", "duckling", "parentDuck", "dog",
    ]
    private static let foley = ["lift", "land", "door", "happy", "breeze", "ruleTick", "ruleChord", "stamp"]
    private static let folder = "Assets/Sound/Drive"
    private static let leadLevels: [Float] = [0.42, 0.61, 0.28]
    private let duckGain: Float
    private let maxVoices: Int
    private let session = AVAudioSession.sharedInstance()
    private var venue: Venue?
    private var theme = "opening"
    private var base: AVAudioPlayer?
    private var color: AVAudioPlayer?
    private var joy: AVAudioPlayer?
    private var ambience: AVAudioPlayer?
    private var retiring: [AVAudioPlayer] = []
    private var effectsEnabled = true
    private var musicEnabled = true
    private var voices: [String: AVAudioPlayer] = [:]
    private var banks: [String: [Data]] = [:]
    private var moods: [String: CallRotation.Mood] = [:]
    private var calls = CallRotation()
    private var playing: [String] = []
    private var waiting: [String] = []
    private var active = false
    private var audible = false
    private var happy = false
    private var ducked = false
    private var accent = false
    private var accentID = 0
    private var share: Float = 0
    private var variation = 0
    private var lastBeat: TimeInterval = 0
    private var playheads: [String: (offset: TimeInterval, variation: Int)] = [:]
    private var signaled: WorldCue?
    private var lastWarning: Change?
    private var needsSample = true

    /// Output volume alone does not report the hardware silent switch.
    var outputIsZero: Bool { session.outputVolume == 0 }

    init(duckDb: Float = Float(Ride.duckDb), maxCues: Int = Ride.maxCues) {
        duckGain = pow(10, min(0, duckDb) / 20)
        maxVoices = min(2, max(1, maxCues))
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

    private func load(_ name: String, _ ext: String = "m4a", _ folder: String = BusAudio.folder)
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
        happy = false
        share = 0
        variation = 0
        lastBeat = 0
        finishFade()
        clearCues()
        if audible {
            retiring = stems
            for previous in retiring {
                previous.setVolume(0, fadeDuration: 0.38)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self, weak previous] in
                    guard let self, let previous else { return }
                    previous.stop()
                    self.retiring.removeAll { $0 === previous }
                }
            }
        }
        base = nil
        color = nil
        joy = nil
        ambience = nil
        if audible { playScore() }
    }

    private func playScore() {
        if base == nil {
            base = load(theme == "firstBus" ? "opening" : theme)
            if theme == "firstBus" { color = load("sting-bus") }
            if let venue {
                color = load("color-" + venue.rawValue)
                joy = load("joy")
                ambience = load("air-" + venue.rawValue, "m4a", "Assets/Sound")
                if let bookmark = playheads[venue.rawValue] {
                    base?.currentTime = bookmark.offset
                    variation = bookmark.variation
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
        for player in stems {
            player.pause()
            player.volume = 0
        }
        finishFade()
        clearCues()
    }

    private func clearCues() {
        for name in playing { voices[name]?.stop() }
        playing.removeAll()
        waiting.removeAll()
        ducked = false
        accent = false
        accentID &+= 1
    }

    @objc private func interrupted(_ note: Notification) {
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
        stopPlayback()
        base = nil
        color = nil
        joy = nil
        ambience = nil
        voices.removeAll()
        if active { start() }
    }

    func setHappy(_ value: Bool) {
        guard happy != value else { return }
        happy = value
        if happy {
            waiting.removeAll { Self.passengers.contains($0) }
        } else {
            waiting.removeAll { $0 == "happy" }
        }
    }

    func observe(_ room: State) {
        guard audible, venue != nil else { return }
        if room.tick.isMultiple(of: 30), let base {
            let beat = base.currentTime
            if beat + 1 < lastBeat {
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
        let underlay: Float = ducked ? duckGain : 1
        let music: Float = musicEnabled ? underlay * (accent ? 0.7943282 : 1) : 0
        let gain: Float = theme == "firstBus" ? 0.18 : Self.leadLevels[variation]
        let lead: Float = color == nil ? 0 : gain
        let warmth: Float = joy == nil ? 0 : 0.48 * share
        let foundation = sqrt(max(0, 1 - lead * lead - warmth * warmth))
        base?.setVolume(foundation * music, fadeDuration: fade)
        color?.setVolume(lead * music, fadeDuration: fade)
        joy?.setVolume(warmth * music, fadeDuration: fade)
        ambience?.setVolume(effectsEnabled ? underlay : 0, fadeDuration: fade)
        for name in playing where name.hasPrefix("cue-") {
            voices[name]?.setVolume(0.82 * underlay, fadeDuration: fade)
        }
    }

    func signsSatisfied(_ count: Int) {
        guard count > 0 else { return }
        cue(count >= 3 ? "ruleChord" : "ruleTick")
    }

    private func duckAccent() {
        accentID &+= 1
        let id = accentID
        accent = true
        mix(fade: 0.012)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, self.accentID == id else { return }
            self.accent = false
            self.mix(fade: 0.045)
        }
    }

    private func priority(_ name: String) -> Int {
        if name == "ruleTick" || name == "ruleChord" || name == "stamp" { return 4 }
        if Self.passengers.contains(name) { return 3 }
        if name == "door" || name == "happy" || name.hasPrefix("cue-") { return 2 }
        return 1
    }

    func cue(_ name: String) {
        guard audible, effectsEnabled, voices[name] != nil || banks[name] != nil,
            !playing.contains(name), !waiting.contains(name)
        else { return }
        if priority(name) == 4 && playing.count >= maxVoices,
            let index = playing.firstIndex(where: { priority($0) < 4 })
        {
            let old = playing.remove(at: index)
            voices[old]?.stop()
        }
        if playing.count == maxVoices && (name == "lift" || name == "land") { return }
        let index = waiting.firstIndex { priority($0) < priority(name) } ?? waiting.endIndex
        waiting.insert(name, at: index)
        if waiting.count > maxVoices { waiting.removeLast() }
        fillVoices()
    }

    private func fillVoices() {
        while playing.count < maxVoices && !waiting.isEmpty {
            let name = waiting.removeFirst()
            if let clips = banks[name] {
                guard
                    let take = calls.take(
                        name, mood: moods[name] ?? .uneasy, now: ProcessInfo.processInfo.systemUptime)
                else { continue }
                var player: AVAudioPlayer?
                if clips.indices.contains(take) { player = try? AVAudioPlayer(data: clips[take]) }
                let call = player ?? load(name, "wav", "Assets/Sound")
                call?.delegate = self
                call?.volume = 0.82
                voices[name] = call
            }
            guard let sound = voices[name] else { continue }
            if name.hasPrefix("cue-") { sound.volume = ducked ? 0.82 * duckGain : 0.82 }
            sound.currentTime = 0
            if sound.play() {
                playing.append(name)
                if priority(name) == 4 { duckAccent() }
            }
        }
        let pressing = playing.contains { Self.passengers.contains($0) }
        if pressing != ducked {
            ducked = pressing
            mix(fade: pressing ? 0.046 : 0.34)
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        retire(player)
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        retire(player)
    }

    private func retire(_ player: AVAudioPlayer) {
        guard audible, !player.isPlaying else { return }
        playing.removeAll { voices[$0] === player }
        fillVoices()
    }
}
