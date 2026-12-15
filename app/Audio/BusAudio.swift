import AVFoundation
import Foundation

/// A main-thread, local-only mixer. Both PCM stems run continuously in sync.
/// Only the musical layer follows room mood. No audio state enters the simulation.
final class BusAudio: NSObject, AVAudioPlayerDelegate {
    private static let passengers = [
        "cat", "owl", "parrot", "skunk", "bunny", "duckling", "parentDuck", "dog",
    ]
    private static let foley = ["lift", "land", "door", "happy", "breeze"]

    private let duckGain: Float
    private let maxVoices: Int
    private let session = AVAudioSession.sharedInstance()
    private var journey: AVAudioPlayer?
    private var sunshine: AVAudioPlayer?
    private var voices: [String: AVAudioPlayer] = [:]
    private var playing: [String] = []
    private var waiting: [String] = []
    private var active = false
    private var audible = false
    private var happy = false
    private var ducked = false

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

    private func load(_ name: String) -> AVAudioPlayer? {
        guard
            let url = Bundle.main.url(
                forResource: name, withExtension: "wav", subdirectory: "Assets/Sound"),
            let player = try? AVAudioPlayer(contentsOf: url)
        else {
            #if DEBUG
                print("Missing or invalid sound", name)
            #endif
            return nil
        }
        return player
    }

    private func prepare() {
        journey = load("journey")
        sunshine = load("sunshine")
        for loop in [journey, sunshine].compactMap({ $0 }) {
            loop.numberOfLoops = -1
            loop.volume = 0
            loop.prepareToPlay()
        }
        for name in Self.passengers + Self.foley {
            guard let sound = load(name) else { continue }
            sound.delegate = self
            sound.volume = 0.85
            sound.prepareToPlay()
            voices[name] = sound
        }
    }

    func start() {
        active = true
        guard !audible else { return }
        do {
            // Ambient mixes with the listener's music and observes the silent switch.
            try session.setCategory(.ambient)
            try session.setActive(true)
        } catch {
            return
        }
        if journey == nil { prepare() }
        guard let journey else { return }
        sunshine?.currentTime = journey.currentTime
        let downbeat = journey.deviceCurrentTime + 0.06
        guard journey.play(atTime: downbeat) else { return }
        sunshine?.play(atTime: downbeat)
        audible = true
        mix(fade: 0.48)
    }

    func pause() {
        active = false
        stopPlayback()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func stopPlayback() {
        audible = false
        journey?.pause()
        sunshine?.pause()
        journey?.volume = 0
        sunshine?.volume = 0
        for name in playing { voices[name]?.stop() }
        playing.removeAll()
        waiting.removeAll()
        ducked = false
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
        journey = nil
        sunshine = nil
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
        if audible { mix(fade: value ? 1.1 : 0.62) }
    }

    private func mix(fade: TimeInterval) {
        let level: Float = 0.82 * (ducked ? duckGain : 1)
        journey?.setVolume(level, fadeDuration: fade)
        sunshine?.setVolume(happy ? level : 0, fadeDuration: fade)
    }

    private func priority(_ name: String) -> Int {
        if Self.passengers.contains(name) { return 3 }
        if name == "door" || name == "happy" { return 2 }
        return 1
    }

    func cue(_ name: String) {
        guard audible, voices[name] != nil, !playing.contains(name), !waiting.contains(name) else {
            return
        }
        // A lift or landing loses its meaning if heard after the gesture.
        if playing.count == maxVoices && (name == "lift" || name == "land") { return }
        let index = waiting.firstIndex { priority($0) < priority(name) } ?? waiting.endIndex
        waiting.insert(name, at: index)
        if waiting.count > maxVoices { waiting.removeLast() }
        fillVoices()
    }

    private func fillVoices() {
        while playing.count < maxVoices && !waiting.isEmpty {
            let name = waiting.removeFirst()
            guard let sound = voices[name] else { continue }
            sound.currentTime = 0
            if sound.play() { playing.append(name) }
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
