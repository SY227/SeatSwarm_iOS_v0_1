#!/usr/bin/env python3
"""Validate a QA-only Release simulator stress capture."""
import json
import math
from pathlib import Path
import sys
import frame_work
from frame_work import frame_times


def pair_layouts(row, times):
    # Derive every selection from the original frame clock, including
    # warm-up. The same cache key can recur after skipping an entire phase.
    expected = []
    phase = -1
    for i, t in enumerate(times):
        step = int((t - times[0]) * 2)
        if step != phase:
            expected.append((i, step))
            phase = step
    if row['selections'] != len(expected) or len(row['pairs']) != len(expected):
        raise ValueError("INV-164 missing or duplicate selection")
    previous = 0
    reused = 0
    for n, ((i, step), pair) in enumerate(zip(expected, row['pairs']), 1):
        if (pair['selection'], pair['sample'], pair['phase'], pair['before']) != (n, i, step, previous):
            raise ValueError(f"INV-164 mismatched selection {n} at sample {i}")
        delta = pair['after'] - previous
        if delta == 0 and i and times[i] - times[i-1] >= .5 and (step - expected[n-2][1]) % 2 == 0:
            print(f"INV-164 reuse at selection {n}, sample {i}, gap {(times[i]-times[i-1])*1000:.3f} ms")
            reused += 1
        elif delta != 1:
            raise ValueError(f"INV-164 selection {n} at sample {i} produced {delta} layouts")
        previous = pair['after']
    if previous != row['layouts']:
        raise ValueError("INV-164 unpaired layout")
    print(f"INV-164 matched {len(expected)} selections, {reused} explained reuses.")


def check_frames(row, seconds):
    frames, layout = row['frameMS'], row['layoutUS']
    if row['riders'] != 200 or row['signs'] != 48 or row['warmup'] != 2:
        raise ValueError("Expected 200 riders and 48 signs after a two-second warmup.")
    if len(frames) != len(layout) or not frames:
        raise ValueError("Incomplete capture.")
    if not all(math.isfinite(x) and x > 0 for x in frames):
        raise ValueError("Invalid frame interval.")
    if not all(math.isfinite(x) and x >= 0 for x in layout):
        raise ValueError("Invalid placement interval.")
    total = sum(frames) / 1000
    if total < seconds - 1e-6 or abs(total - row['seconds']) > 0.001:
        raise ValueError("Capture ended early or samples were lost.")
    if row['selections'] < seconds or row['voiceRequests'] < seconds:
        raise ValueError("Note or voice load missing.")
    p95 = sorted(frames)[math.ceil(len(frames) * .95) - 1]
    p99 = sorted(layout)[math.ceil(len(layout) * .99) - 1]
    slow = []
    elapsed = 0
    for frame in frames:
        elapsed += frame
        if frame > 33:
            slow.append(elapsed)
    print(f"Stress room 200 riders and 48 signs over {total:.3f} seconds, {len(frames)} intervals.")
    print(f"p95 {p95:.3f} ms, peak {max(frames):.3f} ms, {len(slow)} intervals above 33 ms.")
    print(f"{row['layouts']} layouts, cached path p99 {p99:.2f} µs, "
          f"{row['selections']} selections and {row['voiceRequests']} rider voice requests.")
    times = frame_times(row['stamps'])
    measured = [t for t in times if t-times[0] >= row['warmup']]
    if len(measured) != len(frames) + 1 or any(
            not math.isclose((b-a)*1000, d, rel_tol=1e-10)
            for a, b, d in zip(measured, measured[1:], frames)):
        raise ValueError("INV-160 stress samples differ from the SpriteKit clock")
    if seconds < 300:
        print("Smoke check only. Run the full five minutes for a stress budget result.")
        return



def evaluate(row, seconds, work, output):
    pair_layouts(row, frame_times(row['stamps']))
    check_frames(row, seconds)
    return frame_work.check(row['stamps'], work, output)


if __name__ == '__main__':
    try:
        path = Path(sys.argv[1])
        with path.with_suffix('.csv').open('w', newline='') as stream:
            evaluate(json.loads(path.read_bytes()), int(sys.argv[2]), frame_work.load(path), stream)
    except (KeyError, ValueError, OSError, IndexError, TypeError) as error:
        sys.exit(str(error))
