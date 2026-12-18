"""The frame following the 170th selection remains in the measured population."""
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/'ci'))
import frame_work

sample = json.loads((root/'docs/evidence/build10/3d2f3fd/selection.json').read_text())
assert sample['pair']['sample'] == 4938 and sample['pair']['selection'] == 170
for index,frame in enumerate(sample['work']['frames']):
    assert frame['index'] == 4938+index
    frame['index'] = index
a,b = frame_work.validate(sample['stamps'],sample['work'])
assert a.tick == b.tick == 5070 and a.named['Rule note'] > 5
assert b.named['Main between callbacks'] > 41 and b.classification == 'app stall'
assert frame_work.grade([a,b]).stalls == 1


def check(src):
    assert 'pages: [Species: DetailSheet]' in src, 'One mutable detail sheet still rebuilds the entire cast'
    assert 'pages[rider] = page' in src and 'sheet.bound = next' in src
    assert 'sheet.layoutKey = nil' in src and 'sheet.layoutKey == key' in src
    assert 'category: traits.preferredContentSizeCategory' in src and 'lane: lane' in src
    assert 'sheet.isHidden = true' in src and 'sheet.isHidden = false' in src
    assert 'narration.accessibilityLabel' in src and 'sheet.contentOffset = .zero' in src
    assert 'ClarityTiming.begin("Wish mark")' in src and 'ClarityTiming.begin("Detail binding")' in src


note=(root/'app/Render/Story/RideNote.swift').read_text()
check(note)
for old in ('sheet.bound = next', 'sheet.layoutKey = nil', 'sheet.layoutKey == key', 'pages[rider] = page'):
    try:
        check(note.replace(old,''))
    except AssertionError:
        continue
    raise AssertionError(old)
print('INV-173 selection PASS · captured post-selection stall retained and detail invalidation checked.')
