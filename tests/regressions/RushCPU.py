"""N4. Replay all 488 Rush CPU intervals from bc90cbd, performance 1."""
from contextlib import redirect_stdout
from dataclasses import replace
from hashlib import sha256
from io import StringIO
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'ci'))
import frame_work
import ost_runtime


def main():
    raw = Path(__file__).with_suffix('.json').read_bytes()
    if sha256(raw).hexdigest() != 'a719539a8ed6aeac1015d6e93196126be86471e27753e9587ac68a247f3101ee':
        raise AssertionError('Build 12 Rush fixture changed')
    trace = json.loads(raw)
    # Keep every CPU, wall and audio maximum. Only the peak needs the full
    # span tree. Rebase its index for the single-interval clock validator.
    samples = [frame_work.Sample(i, tick, elapsed, wall, app, {} if audio is None else {'audio': audio})
               for i, (tick, elapsed, wall, app, audio) in enumerate(trace['samples'])]
    work = trace['work']
    index = work['frames'][0]['index']
    isolated = dict(work, frames=[dict(work['frames'][0], index=0)])
    peak, = frame_work.validate(trace['stamps'], isolated)
    original = samples[index]
    if (len(samples) != 488 or index != 334 or peak.tick != 351 or peak.app != 40.442083
            or (peak.wall, peak.app, peak.tick) != (original.wall, original.app, original.tick)):
        raise AssertionError('Wrong Rush frame or clock')
    samples[index] = replace(peak, index=index, elapsed=original.elapsed)
    log = StringIO()
    try:
        with redirect_stdout(log):
            ost_runtime.grade(trace['timing'], samples, trace['source']['variant'])
    except ValueError as error:
        if type(error) is not ValueError or str(error) != (
                'INV-173 app work over budget · p95 2.961375 ms, peak 40.442083 ms, 1 frames over 33 ms'):
            raise
    else:
        raise AssertionError('The recorded A/Rush CPU failure was accepted')
    details = log.getvalue()
    for item in ('INV-203 frame 334 tick 351 app 40.442083 ms wall 57.288583 ms',
                 'Main between callbacks 40.158833 ms', 'Rule note 29.469625 ms',
                 'Detail binding 12.539291 ms', 'Note layout 10.183125 ms'):
        if item not in details:
            raise AssertionError('Missing CPU attribution ' + item)
    print(details, end='')
    print('PASS N4 · rejected the recorded 40.442083 ms A/Rush peak across 488 intervals')


if __name__ == '__main__':
    main()
