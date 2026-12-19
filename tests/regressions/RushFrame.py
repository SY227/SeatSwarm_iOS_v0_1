"""D100. Exercise the real list and seat input methods between two update callbacks."""
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
scene = (root / 'app/Render/Gameplay/RideScene.swift').read_text()
update = scene.split('override func update(')[1].split('private func redraw()')[0]
assert update.rstrip().endswith('redraw()\n    }')
selection = scene[scene.index('    func selectFromList('):scene.index('    private func inspectRider(')]
spoken = scene[scene.index('    func chooseSpoken('):scene.index('    func refreshAccess(')]
assert not any(word in selection for word in ('profileClock', 'measuring', 'isolated', 'targetEnvironment'))

# Keep UIKit and SpriteKit out of the Linux probe. The redraw spy records
# the chosen rider at publication, just like the real rule note.
probe = """
typealias Species = Int
typealias SeatID = Int
enum Command: Equatable { case drop(Species, SeatID) }
enum UIAccessibility { static var isVoiceOverRunning = false }
struct View { var isPaused = false }
struct Room {
    var tick = 363, seed = 227, tuning = 0, commitGuard = false
    var stage: Room { self }
    let cast = [1, 2]
    var seating: Room { self }
    func seat(of rider: Species) -> SeatID? { rider }
    func occupant(_ seat: SeatID) -> Species? { seat }
}
struct Cabin {
    var isEstablishing = false, zoom = 1
    var signs: Cabin { self }
    func clearDemonstration() {}
    func pan(to: Species, in: Room, reduced: Bool) {}
    func wave(_ riders: [Species]) {}
    func accent(_ rider: Species, worse: Bool, delay: Double, duration: Double, reduced: Bool) {}
}
final class Scene {
    var view: View? = View()
    var isPaused = false, finished = false, entryHeld = false, awaitingAdvance = false, reduced = false
    var lastInteraction = 0, nextSpokenTick = 700
    var chosen: Species?, manualHint: Int?, playback: Int?
    var pending = [Command]()
    var isManipulating: Bool { !pending.isEmpty }
    let cabin = Cabin(), bus = Room()
    var notes = [Species?]()
    func reset(seed: Int, tuning: Int = 0, guarded: Bool = false) { fatalError() }
    func redraw() { notes.append(chosen) }
""" + selection + spoken + """
}
let move = Scene()
move.selectFromList(1)
precondition(move.chosen == 1 && move.lastInteraction == 363 && move.nextSpokenTick == 0)
precondition(move.chooseSpoken(2) && move.pending == [.drop(1, 2)])
move.redraw()
guard move.notes == [nil] else {
    print("FAIL INV-203: published an intermediate rider sheet for a same-frame drop")
    exit(1)
}
let inspect = Scene()
inspect.selectFromList(1)
inspect.redraw()
precondition(inspect.notes == [1])
precondition(inspect.chooseSpoken(2) && inspect.pending == [.drop(1, 2)])
inspect.redraw()
precondition(inspect.notes == [1, nil])
let change = Scene()
change.selectFromList(1)
change.selectFromList(2)
change.redraw()
precondition(change.notes == [2])
for mode in 0..<4 {
    let immediate = Scene()
    immediate.isPaused = mode == 0
    immediate.view?.isPaused = mode == 1
    UIAccessibility.isVoiceOverRunning = mode == 2
    immediate.selectFromList(2, presentImmediately: mode == 3)
    precondition(immediate.notes == [2])
}
"""
if shutil.which('swiftc'):
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / 'main.swift'
        binary = Path(folder) / 'selection'
        path.write_text('import Foundation\n' + probe)
        subprocess.run(['swiftc', '-swift-version', '5', str(path), '-o', str(binary)], check=True, timeout=90)
        subprocess.run([str(binary)], check=True, timeout=15)
    print('PASS INV-203 · same-frame drop, persistent selection, paused scene/view, VoiceOver and inventory')
else:
    assert selection.count('redraw()') == 1
    assert selection.index('chosen = rider') < selection.index('if presentImmediately') < selection.index('redraw()')
    print('SKIPPED INV-203 compiled input probe requires swiftc')
tour = (root / 'app/Debug/Tour.swift').read_text()
warmup = tour.split('func auditWarmup(')[1].split('private func collectConcert(')[0]
assert 'game.selectFromList(rider, presentImmediately: true)' in warmup
