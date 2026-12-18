"""Keep the 9f33cb4 failure in the sample. UI state changes at commit, with no deferral."""
from pathlib import Path
import json
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root/'ci'))
import frame_work

raw = json.loads((root/'docs/evidence/build10/9f33cb4/binding.json').read_bytes())
assert raw['source']['commit'] == '9f33cb4be99c8d23568dbe532fc070d32d480717'
frame, = raw['work']['frames']
assert frame['index'] == 4973 and frame['tick'] == 5039
frame['index'] = 0
samples = frame_work.validate(raw['interval'], raw['work'])
assert samples[0].app == 47.460917 and samples[0].named['Peek binding'] > 38
assert samples[0].named['list'] > 38 and samples[0].named['Ticket'] < 1
assert frame_work.grade(samples).stalls == 1


def check(code):
    button = code.split('private final class PeekButton:')[1].split('private final class DetailSheet:')[0]
    binding = button.split('func update(_ row: PeekRow)')[1].split('discardFaces()')[0]
    assert 'current?.spoken ?? super.accessibilityLabel' in button
    assert 'UIAccessibility.isVoiceOverRunning' in binding
    assert 'panel.layer.isHidden = true' in binding and 'let next = target.layer' in binding
    assert binding.index('panel = target') < binding.index('next.isHidden = false')
    assert 'face.layer.isHidden = true' in button and 'async' not in binding
    assert 'CATransaction.setDisableActions(true)' in code.split('private func refreshPeek')[1]
    assert 'peekScroll.accessibilityElements = ordered.map' in code
    assert 'func moveRows(' in code and 'cell.update(row)' in code


note = (root/'app/Render/Story/RideNote.swift').read_text()
check(note)
for marker in ['panel.layer.isHidden = true', 'face.layer.isHidden = true', 'next.isHidden = false',
               'panel = target', 'UIAccessibility.isVoiceOverRunning', 'current?.spoken']:
    try:
        check(note.replace(marker, ''))
    except (ValueError, AssertionError):
        continue
    raise AssertionError(marker)
print('INV-173 PASS · 47.461 ms binding rejected, live layer and speech controls checked')
