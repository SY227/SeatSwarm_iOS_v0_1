"""Stage 48 at tick 11760. Move only the four buttons displaced by Cat."""
from pathlib import Path
import json
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
stage = json.loads((root / 'content/stages/concert/48.json').read_bytes())
assert stage['today'][0] == ['openView!']
assert stage['graph']['seats'][0]['side'] == 'left'
assert [(x['at'], x['side']) for x in stage['timeline'][6:8]] == [(10080, 'left'), (11760, 'right')]
note = (root / 'app/Render/Story/RideNote.swift').read_text()
method = note[note.index('    private func moveRows('):note.index('    private func arrangePeek(')]

# Use the production positioning code with instrumented, fixed-size controls.
# Seed 227, first legal Concert move Cat 11→0. Only Cat's Open view flips.
probe = """
import Foundation
final class PeekButton {
    var reads = 0, sizes = 0, writes = 0
    var box = CGRect(x: 0, y: 0, width: 126, height: 45)
    var bounds: CGRect { sizes += 1; return box }
    var center: CGPoint { didSet { writes += 1 } }
    var frame: CGRect {
        get {
            reads += 1
            return CGRect(x: 0, y: center.y - box.height / 2, width: box.width, height: box.height)
        }
        set { center = CGPoint(x: newValue.midX, y: newValue.midY) }
    }
    init(_ slot: Int) { center = CGPoint(x: 63, y: 45 * CGFloat(slot) + 22.5) }
}
let visibleCells = (0..<8).map(PeekButton.init)
""" + method + """
// Rider order [1,4,5,0,2,3,6,7] → [0,1,4,5,2,3,6,7].
let next = [3,0,1,2,4,5,6,7].map { visibleCells[$0] }
precondition(moveRows(next))
for (index, cell) in next.enumerated() {
    precondition(cell.center == CGPoint(x: 63, y: 45 * CGFloat(index) + 22.5))
    precondition(cell.writes == (index < 4 ? 1 : 0))
}
let frames = next.map { $0.reads }.reduce(0, +)
let sizes = next.map { $0.sizes }.reduce(0, +)
print("Concert 48 row positioning · frame reads", frames, "bounds reads", sizes)
guard frames == 0 && sizes <= next.count else {
    print("FAIL Concert order rereads UIKit geometry for an equal-height permutation")
    exit(1)
}
next[7].box.size.height += 1
precondition(!moveRows(next))
precondition(!moveRows(Array(next.dropLast())))
precondition(next.map { $0.writes }.reduce(0, +) == 4)
"""
if shutil.which('swiftc'):
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / 'main.swift'
        binary = Path(folder) / 'order'
        path.write_text(probe)
        subprocess.run(['swiftc', '-swift-version', '5', str(path), '-o', str(binary)], check=True, timeout=90)
        subprocess.run([str(binary)], check=True, timeout=15)
else:
    print('SKIPPED compiled Concert order probe requires swiftc')
order = note.split('let order = ClarityTiming.begin("Peek order")')[1].split('order.end()')[0]
assert order.index('if newRoom') < order.index('for old in visibleCells')
assert 'peekScroll.accessibilityElements = ordered.map' in order
assert 'cell.frame' not in method and 'cell.center' in method
print('Concert order PASS · tick 11760, size fallback, cast change and speech order')
