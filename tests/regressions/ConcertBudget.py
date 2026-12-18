"""Replay both actual failures from a44f459. Reject the overrun even in a long wall interval."""
import json
from pathlib import Path
import sys
from ClaritySpans import audio, frame_work

root = Path(__file__).resolve().parents[2]
data = json.loads((root/'docs/evidence/build10/a44f459/concert-2.json').read_text())
frame, = data['work']['frames']
assert frame['index'] == 15906 and frame['tick'] == 1679
assert data['slowCue']['ms'] == max(data['audio']['audioWait'])
# Keep both clocks and the entire nested timeline of this one interval.
frame['index'] = 0
samples = frame_work.validate(data['interval'], data['work'])
assert samples[0].named['list'] > 21 and samples[0].app == 33.761083
assert samples[0].classification == 'app stall'
try:
    frame_work.grade(samples).require_budget()
except ValueError as failure:
    assert 'INV-173 app work over budget' in str(failure)
else:
    sys.exit('Accepted the measured rider list stall')
try:
    audio(data['audio'], True)
except ValueError as failure:
    assert 'INV-163 audio wait exceeded' in str(failure)
else:
    sys.exit('Accepted the measured late cue')
print('Concert replay PASS · rejected both historical failures on the original budgets.')
