"""Keep the second tick-zero callback, including work after SpriteKit returns."""
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'ci'))
import frame_work

sample=json.loads((root/'docs/evidence/build10/913a71c/first-display.json').read_bytes())
assert sample['source']['commit']=='913a71c26c5024d1ec68248b11a4a083fc410af7'
assert sample['pair']['sample']==0 and sample['pair']['selection']==1
frames=frame_work.validate(sample['stamps'],sample['work'])
assert len(frames)==3 and frames[1].tick==frames[0].tick==0
assert frames[1].named['Main between callbacks']>72 and frames[1].named['Note paper draw']<1
try:
    frame_work.grade(frames).require_budget()
except ValueError as error:
    assert 'INV-173' in str(error)
else:
    raise AssertionError('Still must reject the original 72.600 ms partial launch')

def guards(stress,note):
    assert 'sheet.prepareInk()' in note and 'row.prepareInk()' in note
    assert 'check.layer.displayIfNeeded()' in note and 'copy.layer.displayIfNeeded()' in note
    assert 'CATransaction.setCompletionBlock' in stress and 'note.layer.displayIfNeeded()' in stress
    assert 'self.game.bus.tick == 0 || self.game.frameSamples.count < 2' in tour
    assert 'rendered: Bool = false' in tour and 'afterProfileEntry { [weak self] in' in tour
    assert stress.index('afterProfileEntry(rendered: true)') < stress.index('CATransaction.begin()')
    assert stress.index('CATransaction.setCompletionBlock') < stress.index('canvas.presentScene(crowd)')
    assert stress.index('canvas.presentScene(crowd)') < stress.index('entry.end()')
    assert 'for i in 0..<200' in stress and 'if i < 48' in stress and 'warmup = 2.0' in stress
    assert stress.index('ClarityTiming.beginFrame(') < stress.index('read?(readings[')
    assert stress.index('read?(readings[') < stress.index('guard t >= warmup')
    assert 'let step = Int(t * 2)' in stress and 'for name in Art.names' in stress
    assert 'sleep(' not in stress and 'asyncAfter' not in stress


tour=(root/'app/Debug/Tour.swift').read_text()
stress=(root/'app/Debug/StressRoom.swift').read_text()
note=(root/'app/Render/Story/RideNote.swift').read_text()
guards(stress,note)
for marker in ('sheet.prepareInk()', 'row.prepareInk()', 'CATransaction.setCompletionBlock',
               'ClarityTiming.beginFrame(', 'if i < 48', 'for name in Art.names'):
    try:
        guards(stress.replace(marker,''),note.replace(marker,''))
    except (AssertionError,ValueError):
        continue
    raise AssertionError(marker)
print('INV-173 first display PASS · second callback retained, historical stall and six mutations rejected')
