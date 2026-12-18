"""N1 and N3 replay the Build 11 simulator failures with the shipping graders."""
from hashlib import sha256
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'ci'))
import frame_work
import ClaritySpans


def reject(operation, expected):
    try:
        operation()
    except ValueError as error:
        if not str(error).startswith(expected):
            raise
        print('Recorded failure:', error)
        return
    raise AssertionError('Regression was accepted: ' + expected)


def first_frame(route):
    sample, = frame_work.validate(route['stamps'], route['work'])
    return sample


def main():
    raw = Path(__file__).with_suffix('.json').read_bytes()
    if sha256(raw).hexdigest() != '25c0a06d472ac31c9eea205732d4a8a44f21a0badd766f36808167618e2800a7':
        raise AssertionError('Build 11 trace fixture changed')
    capture = json.loads(raw)
    bus, rush, wedding = (capture[k] for k in ('bus', 'rush', 'wedding'))

    # A separate passing route checks both graders against real measurements.
    ClaritySpans.audio(bus['timing'], True)
    frame_work.grade([first_frame(bus)]).require_budget()

    # Keep all eleven waits. The original recorder only named ticks for slow spans.
    if [s['ms'] for s in rush['slowWaits']] != rush['timing']['audioWait'][-6:]:
        raise AssertionError('The winning sequence must match the original queue trace')
    reject(lambda: ClaritySpans.audio(rush['timing'], True), 'INV-163 audio wait exceeded')
    print('PASS N1 · 295a69e Rush waits rejected at the winning move, ticks 384–385')

    # Retain frame zero with every measured span. For the remaining 544 intervals,
    # only the timing columns are needed to reproduce the full-route p95 and peak.
    first = first_frame(wedding)
    samples = [first] + [frame_work.Sample(i, tick, elapsed, wall, app, {})
                         for i, (tick, elapsed, wall, app) in enumerate(wedding['tail'], 1)]
    stats = frame_work.grade(samples)
    if (len(samples) != 545 or stats.stalls != 1 or stats.p95 != 2.313542
            or stats.peak != first.app or first.app != 100.665583 or first.tick != 0
            or round(first.named['Main between callbacks'], 6) != 100.331416):
        raise AssertionError('Unexpected Wedding frame attribution or summary')
    reject(stats.require_budget, 'INV-173 app work over budget')
    print('PASS N3 · f531b43 Wedding stall rejected, 100.331416 ms between callbacks on frame 0')


if __name__ == '__main__':
    main()
