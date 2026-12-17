#!/usr/bin/env python3
"""Recalculate INV-160 through INV-164 across one commit's six raw simulator captures."""
import argparse
from contextlib import redirect_stdout
from collections import deque
from hashlib import sha256
import io
import json
import math
from pathlib import Path
import sys

import performance
import profile_source
import stress

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tests/regressions'))
import ClaritySpans as spans

LABELS = {
    160: 'Frame clock and INV-68 budgets',
    161: 'Named main-thread coverage',
    162: 'Play-time art and all 48 entries',
    163: 'Cue wait, player pool and landing',
    164: 'Selection and layout pairs',
    'UI': 'List, ring and dispatch spans',
    'Data': 'Entry duration and peak RSS',
}
ERRORS = (ValueError, KeyError, TypeError, IndexError, AttributeError, ArithmeticError, OSError)


def percentile(values, rank):
    return sorted(values)[math.ceil(rank * len(values))-1]


def slowest_minute(times, frames, concert):
    if concert:
        windows = [0] * 5
        for a, b in zip(times, times[1:]):
            elapsed = a - times[0] - 2
            if 0 <= elapsed < 300 and (b-a)*1000 > 33:
                windows[int(elapsed // 60)] += 1
        return max(windows)
    # The separate stress gate counts a rolling 60 seconds.
    window = deque()
    elapsed = peak = 0
    for frame in frames:
        elapsed += frame
        if frame > 33:
            window.append(elapsed)
            while elapsed - window[0] >= 60000:
                window.popleft()
            peak = max(peak, len(window))
    return peak


def positive(value):
    if not math.isfinite(value) or value <= 0:
        raise ValueError('Expected a positive measurement')
    return value


def printable(value):
    if value is None:
        return '—'
    if isinstance(value, float):
        return f'{value:.3f}'
    return str(value).replace('|', '/').replace('\n', ' ')


def table_row(*values):
    print('| ' + ' | '.join(map(printable, values)) + ' |')


class Report:
    def __init__(self, root):
        self.source = profile_source.current()
        self.revision = None
        self.root = root
        self.failed = {key: [] for key in LABELS}
        self.missing = {key: [] for key in LABELS}
        self.seen = set()

    def check(self, key, run, fn, *args):
        try:
            with redirect_stdout(io.StringIO()):
                if fn(*args) is False:
                    raise ValueError('INV-68 frame budget exceeded')
        except ERRORS as error:
            self.failed[key].append(f'{run} {str(error)[:115]}')

    def load(self, path, keys):
        name = str(path.relative_to(self.root))
        try:
            data = path.read_bytes()
            digest = sha256(data).digest()
            if digest in self.seen:
                raise ValueError('duplicate capture')
            self.seen.add(digest)
            rows = json.loads(data)
            if not rows or not isinstance(rows, (list, dict)):
                raise ValueError('empty or invalid capture')
            return rows
        except ERRORS as error:
            records = self.missing if isinstance(error, FileNotFoundError) else self.failed
            for key in keys:
                records[key].append(name if records is self.missing else f'{name} {error}')
            return None

    def inspect(self, path, concert):
        run = str(path.parent.relative_to(self.root))
        try:
            commit = profile_source.validate(path.parent, self.source)
            if self.revision is None:
                self.revision = commit
            elif commit != self.revision:
                raise ValueError('Mixed profile revisions')
        except ERRORS as error:
            # Old captures can be inspected, but a new release needs proof of origin.
            for key in LABELS:
                if key != 164 or not concert:
                    self.missing[key].append(f'{run} source metadata missing or mismatched')
        raw = self.load(path, [160, 161] if concert else [160, 161, 164])
        timing = self.load(path.with_name('ClarityTiming.json'), [160, 161, 162, 163, 'UI', 'Data'])
        values = [None] * 11
        times = []
        if raw:
            try:
                times = performance.frame_times(raw if concert else raw['stamps'])
                if times[-1] - times[0] < 302:
                    raise ValueError('Incomplete five-minute sample')
                frames = ([(b-a)*1000 for a, b in zip(times, times[1:]) if 2 <= a-times[0] < 302]
                          if concert else raw['frameMS'])
                values[:4] = [percentile(frames, .95), max(frames), sum(x > 33 for x in frames),
                              slowest_minute(times, frames, concert)]
            except ERRORS as error:
                for key in (160, 161):
                    self.failed[key].append(f'{run} {error}')
            if concert:
                self.check(160, run, performance.check, raw, io.StringIO())
            else:
                self.check(160, run, stress.check_frames, raw, 300)
                self.check(164, run, stress.pair_layouts, raw, times)
        if timing:
            if not isinstance(timing, dict) or timing.get('clock') != 'SKScene.update':
                self.failed[160].append(run + ' wrong clock')
            self.check(161, run, lambda: spans.attribution(times, timing['over2ms']))
            self.check(162, run, spans.inventory, timing)
            self.check(163, run, spans.audio, timing, concert)
            self.check('UI', run, spans.main_work, timing, concert)
            try:
                waits = timing['audioWait']
                values[4:8] = [len(waits), percentile(waits, .99), max(waits), timing['counters']['staleCues']]
                if concert:
                    values[8] = timing['tasks']['landRequest']['max']
                values[9] = positive(timing['tasks']['Stage entry']['max'])
                values[10] = positive(timing['peakRSSBytes']) / 1048576
            except ERRORS as error:
                self.failed['Data'].append(f'{run} {error}')
        if concert:
            audit = self.load(path.with_name('Prewarm.json'), [162, 163])
            if audit:
                self.check(162, run, spans.inventory, audit, True)
                self.check(163, run, spans.player_pool, audit)
        return values

    def summarize(self):
        print('## Simulator profiles\n')
        print('Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.\n')
        table_row('Profile', 'Capture', 'Frame p95', 'Peak', 'Over 33', 'Worst/min', 'Cues', 'Wait p99', 'Wait max',
                  'Dropped', 'Land max', 'Entry', 'Peak MiB')
        table_row('---', '---', *(['---:'] * 11))
        for name, file in [('Concert', 'Performance.json'), ('Stress', 'StressProfile.json')]:
            captures = sorted(self.root.rglob(file))
            if len(captures) != 3:
                records = self.missing if len(captures) < 3 else self.failed
                for key in LABELS:
                    if key != 164 or name == 'Stress':
                        records[key].append(f'{name} {len(captures)}/3 captures')
            rows = []
            for path in captures:
                values = self.inspect(path, name == 'Concert')
                table_row(name, path.parent.relative_to(self.root), *values)
                rows.append(values)
            if len(rows) == 3:
                table_row(name, '**Worst of three**', *(
                    max(items) if all(isinstance(x, (float, int)) for x in items) else None
                    for items in zip(*rows)))
        print()
        table_row('Check', 'Status', 'Evidence')
        table_row('---', '---', '---')
        for key, title in LABELS.items():
            reasons = self.failed[key] + self.missing[key]
            result = 'FAIL' if self.failed[key] else 'BLOCKED' if self.missing[key] else 'PASS'
            table_row('INV-' + str(key) if isinstance(key, int) else key, result,
                      ' · '.join(reasons) if reasons else title)
        if any(self.missing.values()):
            return 2
        return int(any(self.failed.values()))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path, help='Directory containing only this revision’s RG-4 captures')
    sys.exit(Report(parser.parse_args().folder).summarize())
