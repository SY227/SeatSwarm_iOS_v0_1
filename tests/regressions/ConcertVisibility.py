"""Replay the real Concert failures. Grading must fail after printing the complete diagnostics."""
from contextlib import redirect_stdout
from dataclasses import replace
from io import StringIO
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/'ci'))
import frame_work
import release_metrics

captures = json.loads((ROOT/'docs/evidence/build14/follow-up/concert.json').read_bytes())
captures.append(json.loads((ROOT/'tests/regressions/ConcertFooter.json').read_bytes()))
rows = []
for capture in captures:
    # The timeline validator numbers an isolated interval from zero.
    frame, = capture['work']['frames']
    work = dict(capture['work'], frames=[dict(frame, index=0)])
    row, = frame_work.validate(capture['stamps'], work)
    rows.append(replace(row, index=frame['index']))
    log = StringIO()
    try:
        with redirect_stdout(log):
            frame_work.check(capture['stamps'], work)
    except ValueError as error:
        assert row.app > 33 and 'INV-173 app work over budget' in str(error)
    else:
        assert row.app <= 33
    stalls = [s for s in log.getvalue().splitlines() if s.startswith('INV-203 frame ')]
    if row.app <= 33:
        assert stalls == []
        continue
    assert len(stalls) == 1, f'Missing stall diagnostics for Concert {frame["index"]}'
    assert f'frame 0 tick {row.tick} app {row.app:.6f} ms wall {row.wall:.6f} ms' in stalls[0]
    for name, ms in sorted(row.named.items(), key=lambda pair: -pair[1])[:6]:
        assert f'{name} {ms:.6f} ms' in stalls[0]

# Report every over-15 ms row, including the first and last. A slow wall clock
# by itself must not appear as a CPU stall. This boundary test never grades a build.
report = release_metrics.Report(ROOT)
report.record('Concert', 'recording', rows, frame_work.grade(rows))
edge = [replace(rows[0], index=0, app=15.000001), replace(rows[0], index=1, app=15)]
report.record('Stress', 'edge', edge, frame_work.grade(edge))
table = report.slow_frames()
for fragment in ['11424', '14193', 'Ticket ink 13.869208 ms', 'Rule note 17.442083 ms', '15.000001']:
    assert fragment in table, fragment
assert '15.000000' not in table

workflow = (ROOT/'.github/workflows/clarity.yml').read_text()
profiles = workflow.split('\n  profiles:\n')[1].split('\n  summary:\n')[0]
assert "if: always() && matrix.kind == 'performance'" in profiles
steps = workflow.split('\n  summary:\n')[1].split('\n  alternatives:\n')[0].split('\n      - ')
metrics, = [step for step in steps if 'ci/release_metrics.py profiles' in step]
soundtrack, = [step for step in steps if 'swarm/summary.py profiles' in step]
assert metrics != soundtrack and '--slow-frames' in metrics
assert all('if: always()' in step and 'set -o pipefail' in step for step in (metrics, soundtrack))
assert any('actions/upload-artifact' in step and 'slow-frames-after.md' in step and
           'if: always()' in step for step in steps)
print('PASS full stall attribution, >15 ms report and independent Concert and OST checks')
