"""Reject the original three intervals around the first live list selection."""
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/'ci'))
import frame_work

raw = json.loads((root/'docs/evidence/build10/db0fef7/list-return.json').read_bytes())
assert raw['source']['commit'] == 'db0fef7f31e21f3c16988d99528f6aa0ae8b5f64'
for i, frame in enumerate(raw['work']['frames']):
    assert frame['index'] == 186+i
    frame['index'] = i
samples = frame_work.validate(raw['stamps'], raw['work'])
a, b, c = samples
assert a.named['Detail binding'] > 1 and b.named['list'] > 0.8
assert c.named['Main between callbacks'] > 32 and c.named['Note paper draw'] > 1.7
assert c.tick == 193 and c.app == 33.924084 and c.classification == 'app stall'
assert frame_work.grade(samples).stalls == 1


def check(note, scene):
    layer = note.split('private final class NoteSurface: CALayer')[1].split('final class RideNote:')[0]
    assert 'override func display()' in layer and 'super.display()' in layer
    assert 'page.size == bounds.size' in layer and 'page.scale == contentsScale' in layer
    assert 'contents = page.image' in layer and 'UIGraphics' not in layer
    assert 'override class var layerClass: AnyClass { NoteSurface.self }' in note
    assert 'surface.page = nil' in note and 'paperPages[key]?.cgImage' in note
    assert 'defer { bindPaper() }' in note
    assert 'paintPaper(g)' in note
    selection = scene.split('func selectFromList(')[1].split('private func inspectRider')[0]
    assert selection.count('redraw()') == 1 and 'chosen = rider' in selection
    assert 'inspectRider(' not in selection and 'onReading?' not in selection
    assert 'onReading?(reading, reduced)' in scene.split('private func redraw()')[1].split('cabin.draw(')[0]


note = (root/'app/Render/Story/RideNote.swift').read_text()
scene = (root/'app/Render/Gameplay/RideScene.swift').read_text()
check(note, scene)
for marker in ['page.size == bounds.size', 'page.scale == contentsScale', 'surface.page = nil',
               'contents = page.image', 'defer { bindPaper() }', 'chosen = rider']:
    try:
        check(note.replace(marker, ''), scene.replace(marker, ''))
    except (AssertionError, IndexError):
        continue
    raise AssertionError(marker)
print('INV-173 PASS · live note return, native contents, size and scale fallback and six controls')
