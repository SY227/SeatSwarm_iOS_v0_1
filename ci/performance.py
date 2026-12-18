"""INV-160/173. Report the five wall-time windows and grade the entire CPU trace."""
import json
import math
import sys
from pathlib import Path

import frame_work
from frame_work import frame_times


def wall_series(stamps):
    times = frame_times(stamps)
    if times[-1] - times[0] < 302:
        raise ValueError('Need two seconds of warm-up plus five minutes of continuous samples')
    slow = [0] * 5
    dt = []
    for a, b in zip(times, times[1:]):
        elapsed = a - times[0] - 2
        if 0 <= elapsed < 300:
            d = (b - a) * 1000
            dt.append(d)
            if d > 33:
                slow[int(elapsed // 60)] += 1
    if not dt:
        raise ValueError('No concert intervals in the measured window')
    p95 = sorted(dt)[math.ceil(.95 * len(dt)) - 1]
    print(f'{len(dt):,} wall intervals. p95 {p95:.3f} ms. Max {max(dt):.3f} ms. >33 ms per minute {slow}.')
    return dt


def check(stamps, work, output):
    wall_series(stamps)
    # Include the entire trace, even intervals straddling either edge of a window.
    return frame_work.check(stamps, work, output)


if __name__ == '__main__':
    path = Path(sys.argv[1])
    try:
        with path.with_suffix('.csv').open('w', newline='') as stream:
            check(json.loads(path.read_bytes()), frame_work.load(path), stream)
    except (ValueError, OSError, KeyError, TypeError, IndexError) as exc:
        sys.exit(str(exc))
