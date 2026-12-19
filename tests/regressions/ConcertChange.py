"""Replay the same 11759→11760 Concert change in all three c54d384 recordings."""
from hashlib import sha256
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / 'ci'))
import frame_work

raw = (root / 'docs/evidence/build14/follow-up/concert.json').read_bytes()
assert sha256(raw).hexdigest() == 'cc24f821ebe7af63b9b246ba152a3b049524a650934feebf7c5afa20c8e51096'
traces = json.loads(raw)
assert len(traces) == 3
for trial, trace in enumerate(traces):
    stamps, work = trace['stamps'], trace['work']
    assert [s['tick'] for s in stamps] == [11759, 11760]
    single, = work['frames']
    assert single['index'] == (11679, 11664, 11424)[trial]
    # The validator numbers a single extracted interval from zero.
    row, = frame_work.validate(stamps, dict(work, frames=[dict(single, index=0)]))
    assert row.app == (6.106417, 7.328417, 34.789167)[trial]
    if trial < 2:
        frame_work.grade([row]).require_budget()
        continue
    assert round(row.wall, 3) == 47.824
    assert round(row.named['Ticket ink'], 6) == 13.869208
    assert round(row.named['Peek order'], 6) == 6.201375
    try:
        frame_work.grade([row]).require_budget()
    except ValueError as error:
        assert 'peak 34.789167 ms, 1 frames over 33 ms' in str(error)
    else:
        raise AssertionError('The recorded Concert stall was accepted')
print('PASS Concert switch · accepted both in-budget frames and rejected frame 11424 at 34.789167 ms')
