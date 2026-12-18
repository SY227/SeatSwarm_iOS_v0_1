"""Keep the expensive end-of-ride footer switch in the unmodified CPU gate."""
from pathlib import Path
import json
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/'ci'))
import frame_work

sample = json.loads((root/'docs/evidence/build10/db0fef7/controls.json').read_bytes())
assert sample['source']['commit'] == 'db0fef7f31e21f3c16988d99528f6aa0ae8b5f64'
frame, = sample['work']['frames']
assert frame['index'] == 14082 and frame['tick'] == 14399
frame['index'] = 0
samples = frame_work.validate(sample['interval'], sample['work'])
assert samples[0].app == 62.935917 and samples[0].classification == 'app stall'
assert samples[0].named['Note controls'] > 23 and samples[0].named['Note layout'] > 38
assert samples[0].named['list'] < 0.1 and 'Scene reset' not in samples[0].named
assert frame_work.grade(samples).stalls == 1


def check(note):
    prepare = note.split('func prepareDetails(')[1].split('preparedDetails = room.stage')[0]
    assert 'let paired = [pairedUndo, pairedHint]' in prepare
    assert 'for button in [singleUndo, singleHint]' in prepare
    assert 'tools(paired,' in prepare and 'for button in paired { button.layoutIfNeeded() }' in prepare
    controls = note.split('func setTools(')[1].split('func place(in')[0]
    assert 'let pair = hints && canUndo' in controls
    assert controls.index('hintButton.isHidden = true') < controls.index('usingPair = pair')
    assert controls.index('undoButton.isHidden = true') < controls.index('usingPair = pair')
    assert 'if let bar = peekBar' in controls and 'toolsChanged = true' in controls
    assert 'accessibilityElements = [narration as Any, peekScroll as Any]' in controls
    assert 'button === singleUndo || button === pairedUndo' in note
    assert 'for button in [singleHint, pairedHint]' in note and 'for button in [singleUndo, pairedUndo]' in note
    assert 'peekBar = nil' in note.split('private func reflow()')[1]
    assert 'peekBar = (body, y, size)' in note.split('private func arrangePeek(')[1]
    assert 'guard toolStyle[id] != mode else { continue }' in note


note = (root/'app/Render/Story/RideNote.swift').read_text()
check(note)
for marker in ['if let bar = peekBar', 'pairedUndo, pairedHint', 'usingPair = pair', 'peekBar = nil',
               'button === pairedUndo', 'toolsChanged = true', 'peekBar = (body, y, size)']:
    try:
        check(note.replace(marker, ''))
    except (ValueError, AssertionError):
        continue
    raise AssertionError(marker)
print('INV-173 PASS · final-tick stall rejected, active footer, speech and seven controls verified')
