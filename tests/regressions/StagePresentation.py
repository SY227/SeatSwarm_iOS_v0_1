"""D99. A room that has only uploaded textures must not spend Rush ticks on its first draw."""
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
scene = (ROOT / 'app/Render/Gameplay/RideScene.swift').read_text()
warm = (ROOT / 'app/Render/Gameplay/Prewarm.swift').read_text()
assert 'prewarm.attachScene()' in scene.split('override func didMove')[1].split('override func didChangeSize')[0]
assert 'prewarm.finishSceneUpdate()' in scene.split('override func didFinishUpdate')[1].split('override func update')[0]
live = scene.split('override func update(')[1].split('private func redraw')[0]
assert live.index('profileClock?.append(stamp)') < live.index('prewarm.enterFrame()') < live.index('guard prewarm.ready') < live.index('advance()')
assert 'prewarm.attachScene' not in scene.split('func reset(')[1].split('func watchLast')[0]
assert 'func detachScene()' in warm and 'prewarm.detachScene()' in scene
assert 'guard !' not in live.split('profileClock?.append(stamp)')[0]
if shutil.which('swiftc'):
    source = warm.split('    // Scene presentation begins')[1].split('    // Both upright')[0]
    source = source.split('\n',1)[1]
    program = '''
import Foundation
enum ClarityTiming {
    struct Span { func end() {} }
    static func begin(_ label: String) -> Span { Span() }
}
final class Prewarm {
''' + source + '''
    func uploaded() { texturesReady = true }
}
let entry = Prewarm()
entry.attachScene()
entry.enterFrame()
entry.finishSceneUpdate()
entry.uploaded()
precondition(!entry.ready)
entry.enterFrame()
precondition(!entry.ready)
entry.finishSceneUpdate()
precondition(!entry.ready)
entry.enterFrame()
precondition(entry.ready)
entry.finishSceneUpdate()
entry.enterFrame()
precondition(entry.ready)
entry.attachScene()
entry.finishSceneUpdate()
entry.detachScene()
entry.attachScene()
entry.enterFrame()
precondition(!entry.ready)
entry.finishSceneUpdate()
entry.enterFrame()
precondition(entry.ready)
'''
    with tempfile.TemporaryDirectory() as home:
        path = Path(home) / 'main.swift'
        path.write_text(program)
        binary = Path(home) / 'entry'
        subprocess.run(['swiftc', str(path), '-o', str(binary)], check=True)
        subprocess.run([str(binary)], check=True)
    print('PASS INV-201 · texture upload, first presentation, interrupted entry and reattachment')
else:
    print('SKIPPED INV-201 compiled lifecycle probe requires swiftc')
