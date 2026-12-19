"""Probe the last-tick swap from paired controls to a single Hint at fixed geometry."""
from pathlib import Path
import json
import subprocess
import tempfile
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / "ci"))
import frame_work

record = json.loads((root / "tests/regressions/ConcertFooter.json").read_bytes())
frame, = record['work']['frames']
assert frame['index'] == 14193 and frame['tick'] == 14399
assert record['stamps'][1]['tick'] == 14400
sample, = frame_work.validate(record['stamps'], dict(record['work'], frames=[dict(frame, index=0)]))
assert sample.app == 38.662917 and round(sample.named['Rule note'], 6) == 17.442083
assert sample.named['list'] < 0.05 and sample.named['Ticket'] < 0.16
assert 'Note layout' not in sample.named and 'Ticket ink' not in sample.named
try:
    frame_work.grade([sample]).require_budget()
except ValueError as err:
    assert 'peak 38.662917 ms' in str(err)
else:
    sys.exit('Concert end frame incorrectly accepted')

note = (root/'app/Render/Story/RideNote.swift').read_text()
setter = note[note.index('    func setTools('):note.index('    func place(in window: PlayWindow)', note.index('    func setTools('))]
# Run the real visibility switch and count calls to the geometry and configuration code.
probe = """
import Foundation
enum ClarityTiming {
    struct Marker { func end() {} }
    static func begin(_ name: String) -> Marker { Marker() }
}
final class Button {
    var writes = 0
    var isHidden = true { didSet { writes += 1 } }
}
final class Note {
    var usingPair = false, toolsChanged = false
    let narration = Button(), peekScroll = Button()
    let singleHint = Button(), singleUndo = Button(), pairedHint = Button(), pairedUndo = Button()
    var peekBar: (width: CGFloat, y: CGFloat, size: CGFloat)? = (130, 120, 13)
    var hintButton: Button { usingPair ? pairedHint : singleHint }
    var undoButton: Button { usingPair ? pairedUndo : singleUndo }
    var accessibilityElements: [Any] = []
    var geometry = 0
    func tools(_ buttons: [Button], width: CGFloat, y: CGFloat, size: CGFloat) { geometry += 1 }
    lazy var hintOrder: [Any] = [narration, peekScroll, singleHint]
""" + setter + """
}
let n = Note()
n.setTools(hints:true, canUndo:true)
precondition(n.usingPair && !n.pairedHint.isHidden && !n.pairedUndo.isHidden)
precondition(n.singleHint.writes == 0 && n.singleUndo.writes == 0)
n.geometry = 0
n.singleUndo.writes = 0
n.setTools(hints:true, canUndo:false)
precondition(!n.usingPair && !n.singleHint.isHidden && n.singleUndo.isHidden)
precondition(n.pairedHint.isHidden && n.pairedUndo.isHidden && !n.toolsChanged)
precondition(n.accessibilityElements.count == 3 && n.accessibilityElements[2] as? Button === n.singleHint)
guard n.geometry == 0 && n.singleUndo.writes == 0 else {
    print("FAIL redundant last-frame button work", n.geometry, n.singleUndo.writes)
    exit(1)
}
let previous = n.singleHint.writes
n.setTools(hints:true, canUndo:false)
precondition(n.singleHint.writes == previous)
n.setTools(hints:false, canUndo:true)
precondition(!n.singleUndo.isHidden && n.singleHint.isHidden)
n.setTools(hints:false, canUndo:false)
precondition(n.singleUndo.isHidden && n.singleHint.isHidden && n.toolsChanged)
n.peekBar = nil
n.toolsChanged = false
n.setTools(hints:true, canUndo:false)
precondition(n.toolsChanged && !n.singleHint.isHidden)
"""
with tempfile.TemporaryDirectory() as folder:
    path = Path(folder)/'main.swift'
    path.write_text(probe)
    subprocess.run(['swiftc', '-swift-version', '5', str(path), '-o', folder+'/check'], check=True)
    subprocess.run([folder+'/check'], check=True)
layout = note.split('private func arrangePeek(',1)[1].split('func update(_ next:',1)[0]
assert 'tools([singleHint], width: body, y: y, size: size)' in layout
assert 'let hintOrder' in note or 'var hintOrder' in note
assert 'Note footer visibility' in setter and 'Note footer speech' in setter
print('Concert footer PASS · no last-frame geometry or redundant Undo write, correct speech and fallback')
