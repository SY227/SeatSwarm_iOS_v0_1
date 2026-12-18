"""Build 12. Exercise actual landing output and voice priority without AVFoundation."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
bus = (root/'app/Audio/BusAudio.swift').read_text()
scene = (root/'app/Render/Gameplay/RideScene.swift').read_text()
assert 'private struct LandingOutput {' in bus, 'Winning landing still starts a player before same-frame preemption'
assert 'sound.land(since: landedAt, winning: !oldHappy && bus.happy)' in scene
assert 'defer { sound.finishFrame() }' in scene
assert 'landing?.preempt(old) != true' in bus
assert 'for action in actions { action(self) }' in bus
assert 'output.play()' in bus and 'landing?.stage(name)' in bus
assert 'ClarityTiming.begin("Cue preemption")' in bus and 'ClarityTiming.begin("Venue cadence")' in bus
if not shutil.which('swiftc'):
    print('SKIPPED winning landing playback control requires swiftc')
    raise SystemExit(0)

production = bus[bus.index('private struct LandingOutput {'):bus.index('/// All stems start')]
probe = r"""
private var mixer = VoiceAllocator(limit: 2, decibels: -6)
private var output = LandingOutput()
private var played = [String]()
private var requests = [String]()
private func cue(_ item: VoiceAllocator.Cue) {
    requests.append(item.name)
    if let old = mixer.enqueue(item), !output.preempt(old) { played.append("pause " + old) }
    while let admitted = mixer.start() {
        let name = admitted.name
        output.stage(name) { played.append(name) }
    }
}
cue(.foley("land"))
cue(.rider("cat"))
cue(.stamp("ruleTick"))
precondition(mixer.settle(true))
cue(.swell)
output.stage(nil) { played.append("resolve") }
cue(.world("door"))
cue(.stamp("stamp"))
precondition(played.isEmpty)
precondition(requests == ["land", "cat", "ruleTick", "happy", "door", "stamp"])
output.play()
precondition(played == ["ruleTick", "happy", "resolve"])
precondition(mixer.active.map(\.name) == ["ruleTick","happy"])
mixer.finish("ruleTick")
precondition(mixer.start() == .stamp("stamp"))
mixer.finish("happy")
precondition(mixer.start() == .world("door"))
precondition(!output.preempt("alreadyPlaying"))
private var next = LandingOutput()
next.stage("land") { played.append("land") }
next.stage("happy") { played.append("happy") }
next.play()
precondition(played.suffix(2) == ["land", "happy"])
print("PASS winning burst retained protected cues in order and avoided two immediate starts and pauses.")
"""
with tempfile.TemporaryDirectory() as folder:
    target = Path(folder)/'main.swift'
    target.write_text((root/'flow/VoiceAllocator.swift').read_text() + '\n' + production + probe)
    exe = Path(folder)/'landing'
    subprocess.run(['swiftc', '-swift-version', '5', str(target), '-o', str(exe)], check=True, timeout=90)
    subprocess.run([str(exe)], check=True, timeout=15)
