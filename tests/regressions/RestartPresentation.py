"""Protect the end-to-restart boundary measured on the Concert profile."""
from pathlib import Path
import sys
import json

root=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(root/'ci'))
from frame_work import grade, validate

capture=json.loads((root/'docs/evidence/build10/8b913ae/reset.json').read_bytes())
frame,=capture['work']['frames']
assert frame['index']==14242 and frame['tick']==14399
assert capture['interval'][1]['tick']==0 and frame['appMS']==38.909083
assert sum(item['name']=='Rule note' for item in frame['spans'])==2
frame['index']=0
samples=validate(capture['interval'],capture['work'])
assert grade(samples).stalls==1
try:
    grade(samples).require_budget()
except ValueError as ex:
    assert 'INV-173' in str(ex)
else:
    raise AssertionError('Restart was excluded from the CPU gate')


def check(scene, note):
    reset=scene.split('func reset(',1)[1].split('func watchLast()',1)[0]
    assert 'if !liveRestart { redraw() }' in reset, 'Restart forces another presentation inside the last frame'
    assert 'view?.scene === self' in reset and 'bus.ended' in reset
    assert 'view?.isPaused == false' in reset and '!isPaused' in reset and '!entryHeld' in reset
    assert 'bus.stage.fingerprint' in reset and 'prewarm.ready' in reset and 'cabin.ready' in reset
    for site in ('session.start(', 'sound.enter(', 'sound.afterPreparation', 'prewarm.prepare(bus)', 'cabin.reset()'):
        assert site in reset and reset.index(site)<reset.index('if !liveRestart')
    update=scene.split('override func update(',1)[1].split('private func redraw()',1)[0]
    assert 'profileClock?.append(stamp)' in update and update.rstrip().endswith('redraw()\n    }')
    assert 'profileClock' not in reset and 'targetEnvironment' not in reset
    tools=note.split('func setTools(',1)[1].split('func place(in',1)[0]
    assert 'reflow()' not in tools and 'toolsChanged = true' in tools
    assert 'if toolsChanged { reflow() }' in note and 'toolsChanged = false' in note.split('func reflow()')[1]


scene=(root/'app/Render/Gameplay/RideScene.swift').read_text()
note=(root/'app/Render/Story/RideNote.swift').read_text()
check(scene,note)
for old in ['if !liveRestart', 'bus.ended', 'prewarm.prepare(bus)', 'toolsChanged = true']:
    try:
        check(scene.replace(old,''),note.replace(old,''))
    except AssertionError:
        continue
    raise AssertionError(old)
print('INV-173 reset PASS · previous double presentation rejected, reset and all frames stay measured')
