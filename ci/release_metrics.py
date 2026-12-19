#!/usr/bin/env python3
"""Audit six raw simulator captures on one revision, including CPU and wall diagnostics."""
import argparse
from contextlib import redirect_stdout
from collections import deque
from hashlib import sha256
import io
import json
import math
import re
from pathlib import Path
import sys

import frame_work
import performance
import profile_source
import stress

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tests/regressions'))
import ClaritySpans as spans

LABELS = {
    160: 'SpriteKit cadence and D78 simulator budget',
    161: 'Named main-thread coverage',
    162: 'Play-time art and all 48 entries',
    163: 'Cue wait, player pool and landing',
    164: 'Selection and layout pairs',
    173: 'Main-thread p95 ≤ 16.7 ms, peak ≤ 33 ms',
    175: 'Per-frame phase, tick and main-thread coverage',
    187: 'Mood, stem levels, ducking telemetry, deadlines and app budget',
    'Core Audio': 'All six process logs checked for new rate-limit diagnostics',
    'UI': 'List, ring and dispatch spans',
    'Data': 'Entry duration and peak RSS',
}
ERRORS = (ValueError, KeyError, TypeError, IndexError, AttributeError, ArithmeticError, OSError)


# The unified log splits the category from the message. Keep the exact
# exception already covered by clarity_store.AUDIO_RATE, including its rate.
KNOWN_RATE = 'Message send exceeds rate-limit threshold and will be dropped. { reporterID=0, rateLimit=32hz }'


def launch_pid(folder):
    pid, = re.findall(r'(?m)^ai\.foxforgestudio\.SeatSwarmPrototype: ([1-9][0-9]*)\s*$',
                      (folder/'launch.log').read_text())
    return int(pid)


def rate_check(folder):
    pid = launch_pid(folder)
    record = json.loads((folder/'coreaudio.json').read_bytes())
    if record['pid'] != pid or not isinstance(record['entries'], list):
        raise ValueError('Unbound Core Audio log')
    for entry in record['entries']:
        if entry['processID'] != pid or Path(entry['processImagePath']).name != 'SeatSwarm':
            raise ValueError('Unexpected log sender')
        message = entry['eventMessage']
        if re.search(r'rate[- ]?limit|exceeds .*threshold|will be dropped',message,re.I):
            if entry.get('category') != 'carc' or message != KNOWN_RATE:
                raise ValueError('Unrecognized Core Audio diagnostic ' + str(message))
    return sum(row['eventMessage'] == KNOWN_RATE for row in record['entries'])


def validate_mix(timing, concert, summary, all_moods=False):
    totals = timing['counters']
    required = ['mixCalm', 'duckAttack', 'duckRelease', 'mixDucked']
    if all_moods:
        required.extend(('mixRipple', 'mixFinale'))
    zero = ('playersDuringPlay','missesDuringPlay','rendersDuringPlay','staleCues')
    if (any(type(totals.get(k)) != int or totals[k] < 1 for k in required)
            or any(type(totals.get(k)) != int or totals[k] != 0 for k in zero)
            or totals.get('mixUnsafe', 0) != 0 or totals['duckRelease'] > totals['duckAttack']
            or totals['mixDucked'] < totals['duckAttack']):
        raise ValueError('Missing or unsafe stem/ducking telemetry '+str(totals))
    spans.inventory(timing)
    spans.audio(timing, concert)

    if not summary:
        raise ValueError('Missing frame budget')
    summary.require_budget()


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
        self.profiles = []

    def record(self, kind, run, samples, summary):
        slow = [sample for sample in samples if sample.app > 15]
        self.profiles.append((kind, run, len(samples), summary, slow))

    def slow_frames(self):
        lines = ['## Main-thread frames over 15 ms', '',
                 f'Profile revision `{self.revision or "unverified"}`. '
                 f'{len(self.profiles)} of 6 long captures have valid CPU timelines.',
                 'The reporting threshold does not change the 16.7 ms p95 or 33 ms peak limits. '
                 'Span durations overlap and must not be summed.', '',
                 '| Profile | Capture | Intervals | CPU p95 ms | Peak ms | Over 15 ms | Stalls |',
                 '| --- | --- | ---: | ---: | ---: | ---: | ---: |']
        for kind, run, count, stats, slow in self.profiles:
            lines.append(f'| {kind} | {printable(run)} | {count} | {stats.p95:.6f} | '
                         f'{stats.peak:.6f} | {len(slow)} | {stats.stalls} |')
        lines.extend(['', '| Profile | Capture | Frame | Tick | CPU ms | Wall ms | Top spans |',
                      '| --- | --- | ---: | ---: | ---: | ---: | --- |'])
        for kind, run, _, _, slow in self.profiles:
            for sample in slow:
                lines.append(f'| {kind} | {printable(run)} | {sample.index} | {sample.tick} | '
                             f'{sample.app:.6f} | {sample.wall:.6f} | '
                             f'{printable(frame_work.top_spans(sample))} |')
        return '\n'.join(lines) + '\n'

    def check(self, key, run, fn, *args):
        try:
            with redirect_stdout(io.StringIO()):
                if fn(*args) is False:
                    raise ValueError('profile check failed')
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
        frame_keys = [160, 161, 173, 175]
        raw = self.load(path, frame_keys if concert else frame_keys + [164])
        work = self.load(path.with_name('FrameWork.json'), frame_keys + ['UI'])
        timing = self.load(path.with_name('ClarityTiming.json'), [160, 161, 162, 163, 187, 'UI', 'Data'])
        values = [None] * 16
        times, samples = [], []
        if raw:
            try:
                stamps = raw if concert else raw['stamps']
                times = performance.frame_times(stamps)
                if times[-1] - times[0] < 302:
                    raise ValueError('Incomplete five-minute sample')
                if concert:
                    with redirect_stdout(io.StringIO()):
                        frames = performance.wall_series(stamps)
                else:
                    with redirect_stdout(io.StringIO()):
                        stress.check_frames(raw, 300)
                    frames = raw['frameMS']
                values[:4] = [percentile(frames, .95), max(frames), sum(x > 33 for x in frames),
                              slowest_minute(times, frames, concert)]
                if work:
                    samples = frame_work.validate(stamps, work)
            except ERRORS as error:
                for key in frame_keys:
                    self.failed[key].append(f'{run} {error}')
            if not concert:
                self.check(164, run, stress.pair_layouts, raw, times)
        if samples:
            summary = frame_work.grade(samples)
            self.record('Concert' if concert else 'Stress', run, samples, summary)
            values[11:] = [summary.p95, summary.peak, summary.stalls, summary.pauses, summary.longest]
            for key in (160, 173):
                self.check(key, run, summary.require_budget)
        else:
            self.missing['UI'].append(f'{run} missing valid CPU spans')
        if timing:
            if not isinstance(timing, dict) or timing.get('clock') != 'SKScene.update':
                self.failed[160].append(run + ' wrong clock')
            if samples:
                self.check(161, run, lambda: spans.attribution(times, timing['over2ms'], samples))
                self.check('UI', run, spans.main_work, timing, concert, samples)
            self.check(162, run, spans.inventory, timing)
            self.check(163, run, spans.audio, timing, concert)
            self.check(187, run, validate_mix, timing, concert, summary if samples else None)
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
        print('Wall columns retain the original window. App columns include every CPU interval. '
              'Host pauses have wall time over 33 ms and app time at or below 33 ms.\n')
        table_row('Profile', 'Capture', 'Wall p95', 'Wall peak', 'Over 33', 'Worst/min', 'Cues', 'Wait p99', 'Wait max',
                  'Dropped', 'Land max', 'Entry', 'Peak MiB', 'App p95', 'App peak', 'App stalls', 'Host pauses', 'Longest pause')
        table_row('---', '---', *(['---:'] * 16))
        for name, file in [('Concert', 'Performance.json'), ('Stress', 'StressProfile.json')]:
            captures = sorted(self.root.rglob(file))
            if len(captures) != 3:
                records = self.missing if len(captures) < 3 else self.failed
                for key in LABELS:
                    if key != 164 or name == 'Stress':
                        records[key].append(f'{name} {len(captures)}/3 captures')
            rows = []
            for path in captures:
                self.check('Core Audio', str(path.parent.relative_to(self.root)), rate_check, path.parent)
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
    parser.add_argument('--slow-frames', type=Path, help='Write the full over-15 ms CPU table as Markdown')
    args = parser.parse_args()
    report = Report(args.folder)
    status = report.summarize()
    if args.slow_frames:
        table = report.slow_frames()
        args.slow_frames.write_text(table, encoding='utf-8')
        print('\n' + table)
    sys.exit(status)
