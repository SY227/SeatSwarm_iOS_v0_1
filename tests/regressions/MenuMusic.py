"""INV-207. Drive the live routing and mixing methods with recording transports."""
from hashlib import sha256
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
source = (root/'app/Audio/BusAudio.swift').read_text().split('private final class AudioPlayback:')[1]


def part(start, end):
    return source[source.index(start):source.index(end, source.index(start))]


story = part('    func story(', '    func enter(')
old = story.replace('select(nil, name: "base-bus")', 'select(nil, name: "opening")')
assert sha256(old.encode()).hexdigest() == 'a7bb86900e07f02c0115ca1d981f192d0c0706081e98f0f7285ff3ca1f193dfb'
code = (part('    func configure(', '    func start(') + part('    private func clearCues(', '    @objc') +
        part('    func skipCadence(', '    /// Results') + part('    private func mix(', '    func cue('))
# Recording players verify identity, seeks and gain requests, not acoustic output.
methods = '\n'.join(line for line in code.splitlines() if 'os_signpost' not in line)
probe = """
import Foundation
enum AppScreen { case menu, map, settings, opening, ending(EndingKind), transition(Int) }
enum EndingKind: String { case lanternNight, quietRideHome }
enum Venue: String, CaseIterable { case bus, cafe, theater, wedding, ferry, concert }
enum BuildOptions { static let completion = true }
enum ClarityTiming {
    struct Span { func end() {} }
    static func begin(_ tag: String) -> Span { Span() }
    static func count(_ tag: String) {}
}
final class AVAudioPlayer {
    let name: String
    var currentTime: Double = 0, duration: Double = 96, deviceCurrentTime: Double = 10, fade: Double = 0
    var isPlaying = false, numberOfLoops = 0, volume: Float = 0, plays = 0
    init(_ name: String) { self.name = name }
    func prepareToPlay() {}
    func setVolume(_ x: Float, fadeDuration: Double) { volume = x; fade = fadeDuration }
    func play(atTime: Double) { isPlaying = true; plays += 1 }
    func stop() { isPlaying = false }
    func pause() { isPlaying = false }
}
struct AudioTask {
    let action: () -> Void
    func afterFade() { action() }
}
func CACurrentMediaTime() -> Double { 0 }
struct Clock { func arm(now: Double, position: Double, duration: Double) {} }
final class Playback {
    static let passengers: [String] = []
    static let leadLevels: [Float] = [0.42, 0.61, 0.28]
    var clock = Clock(), mixer = VoiceAllocator(limit: 2, decibels: -6), phrase = MusicPhrase()
    var playheads: [String: (offset: Double, variation: Int)] = [:]
    var base, color, joy, cadence, ambience: AVAudioPlayer?
    var venue: Venue?, theme = "opening", active = true, audible = true
    var musicEnabled = true, effectsEnabled = true, ducked = false
    var share: Float = 0, variation = 0, lastBeat: Double = 0
    var retiring: [AVAudioPlayer] = [], voices: [String:AVAudioPlayer] = [:]
    @discardableResult func accent(_ mood: AudioMood) -> Bool { phrase.start(mood, at: 0) }
    func prepareCues() {}
    func load(_ name: String, _ ext: String = "m4a", _ folder: String = "") -> AVAudioPlayer? {
        AVAudioPlayer(name)
    }
""" + methods + """
    func verify() -> Bool {
        story(.opening, next: nil)
        precondition(theme == "firstBus" && base?.name == "opening" && color?.name == "sting-bus")
        precondition(base?.numberOfLoops == -1 && color?.numberOfLoops == 0 && color?.volume == 0.18)
        story(.menu, next: nil)
        guard theme == "base-bus", let bed = base, bed.name == theme else { return false }
        precondition(bed.volume == 1 && bed.fade == 0.38 && bed.numberOfLoops == -1)
        bed.currentTime = 27
        for page in [AppScreen.map, .menu, .settings, .menu] {
            story(page, next: nil)
            precondition(base === bed && bed.plays == 1 && bed.currentTime == 27)
        }
        for _ in 1...2 {
            enter(.bus)
            precondition(base === bed && bed.isPlaying && bed.currentTime == 27 && bed.plays == 1)
            precondition(color?.name == "color-bus" && joy?.name == "joy" && ambience?.name == "air-bus")
            precondition(color?.volume == 0.42 && ambience?.volume == 1 && cadence?.name == "sting-bus")
            precondition(color?.fade == 0.38 && color?.plays == 1 && joy?.plays == 1)
            story(.map, next: nil)
            precondition(base === bed && bed.volume == 1 && bed.plays == 1)
            precondition(color?.volume == 0 && joy?.volume == 0 && ambience?.volume == 0)
        }
        configure(sound: false, music: false)
        enter(.bus)
        precondition(base === bed && bed.volume == 0 && color?.volume == 0 && ambience?.volume == 0)
        configure(sound: true, music: true)
        for destination in Venue.allCases {
            story(.transition(1), next: destination)
            precondition(theme == "sting-" + destination.rawValue && base?.numberOfLoops == 0)
            enter(destination)
            precondition(base?.name == "base-" + destination.rawValue)
            if destination == .bus { precondition(base?.currentTime == 27) }
        }
        for ending in [EndingKind.quietRideHome, .lanternNight] {
            story(.ending(ending), next: nil)
            let song = base
            story(.menu, next: nil)
            precondition(base === song && song?.name == ending.rawValue && song?.plays == 1)
            story(.settings, next: nil)
            story(.menu, next: nil)
            precondition(base?.name == "base-bus" && base?.plays == 1)
        }
        return true
    }
}
guard Playback().verify() else { print("FAIL menu still selects opening"); exit(1) }
print("PASS INV-207 menu, map, settings, bus continuity, mute, six crossings and both endings")
"""
with tempfile.TemporaryDirectory() as directory:
    path = Path(directory)/'main.swift'
    for current in [False, True]:
        path.write_text(probe if current else probe.replace(story, old))
        binary = directory+'/check'
        subprocess.run(['swiftc','-swift-version','5',str(path),'app/Audio/AudioPolicy.swift',
                        'flow/VoiceAllocator.swift','-o',binary],cwd=root,check=True,timeout=90)
        result = subprocess.run([binary],text=True,capture_output=True,timeout=10)
        if current:
            print(result.stdout, end='')
            if result.returncode:
                raise SystemExit(result.stderr or result.returncode)
        else:
            assert result.returncode == 1 and 'FAIL menu still selects opening' in result.stdout
            print('PASS rejected the original 543fb87 story routing')
