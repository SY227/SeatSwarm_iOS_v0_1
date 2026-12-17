"""INV-68. Five fixed one-minute windows after a two-second warm-up."""
import csv
import json
import math
import sys
from pathlib import Path


def frame_times(stamps):
    if not isinstance(stamps, list) or len(stamps) < 2:
        raise ValueError('Missing SpriteKit samples')
    times = []
    for row in stamps:
        if not isinstance(row, dict) or set(row) != {'frame', 'tick'}:
            raise ValueError('INV-160 needs FrameStamp samples, not callback times')
        if type(row['tick']) is not int or row['tick'] < 0:
            raise ValueError('Invalid simulation tick')
        frame = row['frame']
        if not math.isfinite(frame) or times and times[-1] >= frame:
            raise ValueError('Sample clock did not advance')
        times.append(frame)
    return times


def check(stamps, output):
    times = frame_times(stamps)
    if not times or times[-1] - times[0] < 302 or not all(map(math.isfinite, times)):
        raise ValueError('Need two seconds of warm-up plus five minutes of continuous samples')
    slow = [0] * 5
    dt = []
    writer = csv.writer(output, lineterminator="\n")
    writer.writerow(['seconds', 'interval_ms'])
    for a, b in zip(times, times[1:]):
        elapsed = a - times[0] - 2
        if b <= a:
            raise ValueError('Sample clock did not advance')
        if not 0 <= elapsed < 300:
            continue
        d = (b - a) * 1000
        dt.append(d)
        writer.writerow([round(elapsed, 6), round(d, 6)])
        if d > 33:
            slow[int(elapsed // 60)] += 1
    p95 = sorted(dt)[math.ceil(.95 * len(dt)) - 1]
    peak = max(dt)
    print(f'{len(dt):,} intervals. p95 {p95:.3f} ms. Max {peak:.3f} ms. >33 ms per minute {slow}.')
    return p95 <= 16.7 and peak <= 50 and max(slow) <= 1


if __name__ == '__main__':
    path = Path(sys.argv[1])
    with path.with_suffix('.csv').open('w', newline='') as stream:
        if not check(json.loads(path.read_text()), stream):
            sys.exit('INV-68 frame budget exceeded')
