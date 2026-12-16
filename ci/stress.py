#!/usr/bin/env python3
"""Validate a QA-only Release simulator stress capture."""
import json
import math
from pathlib import Path
import sys


def evaluate(row, seconds):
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
    # Offsets alternate every 500 ms. A gap that skips an odd number of
    # phases can return to the *same* geometry. Such a stall still fails
    # the budget, but must not hide the profile or count as a layout miss.
    reused = row['selections'] - row['layouts']
    if not 0 <= reused <= sum(frame >= 500 for frame in frames):
        raise ValueError("Unexpected placement count for the camera changes.")
    if seconds < 300:
        print("Smoke check only. Run the full five minutes for a stress budget result.")
        return
    if p95 > 16.7 or max(frames) > 50 or any(b - a < 60000 for a, b in zip(slow, slow[1:])):
        raise ValueError("Stress room exceeded its frame budget.")


if __name__ == '__main__':
    try:
        evaluate(json.loads(Path(sys.argv[1]).read_text()), int(sys.argv[2]))
    except (KeyError, ValueError, OSError, IndexError) as error:
        sys.exit(str(error))
