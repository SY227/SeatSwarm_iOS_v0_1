"""INV-173. Keep all three costly scenery changes in the launch-to-reset sample."""
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'ci'))
import frame_work

traces=json.loads((root/'docs/evidence/build10/913a71c/concert.json').read_bytes())
samples=[]
for trace in traces:
    raw=trace['work']['frames'][0]
    raw['index']=0
    frame,=frame_work.validate(trace['interval'],trace['work'])
    assert frame.named['Peek binding']>5 and frame.named['Note layout']>1
    assert frame.named['Main between callbacks']>17
    samples.append(frame)
assert sorted(f.tick for f in samples)==[1679,5039,13439]
assert frame_work.grade(samples).stalls==3
assert round(frame_work.grade(samples).peak,3)==38.274


def check(src):
    for term in ('cell.prepareFaces(', 'guard !Art.playing', 'face.bind(option)',
                 'face.prepareInk()', 'faces.first(where:', 'next.isHidden = false',
                 'discardFaces()', 'accessibilityLabel = row.spoken', 'moveRows('):
        assert term in src, term
    assert 'UIGraphicsImageRenderer' not in src.split('private final class PeekButton:')[1].split('private final class DetailSheet')[0]


note=(root/'app/Render/Story/RideNote.swift').read_text()
check(note)
for remove in ('cell.prepareFaces(', 'face.bind(option)', 'face.prepareInk()', 'discardFaces()', 'moveRows('):
    try:
        check(note.replace(remove,''))
    except AssertionError:
        continue
    raise AssertionError(remove)
print('INV-173 PASS · three concert stalls rejected, live content and order controls verified')
