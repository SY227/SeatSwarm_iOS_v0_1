"""D78–79. Join every simulator interval to its measured main-thread CPU spans.

SpriteKit time remains the source of cadence and stress phases. The second clock
is per-thread CPU, so it cannot accrue time while the host deschedules the app.
All intervals count toward the app peak. Device acceptance lives in device_trace.
"""
from dataclasses import dataclass
import csv
import json
import math

PHASES = ('Frame update', 'Evaluate actions', 'Physics and constraints',
          'SKView render preparation', 'Main between callbacks')


def number(value):
    return type(value) in (int, float) and math.isfinite(value)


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
        if not number(frame) or (times and times[-1] >= frame):
            raise ValueError('Sample clock did not advance')
        times.append(frame)
    return times


@dataclass(frozen=True)
class Sample:
    index: int
    tick: int
    elapsed: float
    wall: float
    app: float
    named: dict

    @property
    def classification(self):
        if self.app > 33:
            return 'app stall'
        if self.wall > 33:
            return 'host pause'
        return 'in budget'


def load(path):
    return json.loads(path.with_name('FrameWork.json').read_bytes())


def validate(stamps, work):
    times = frame_times(stamps)
    if (not isinstance(work, dict) or work.get('clock') != 'SKScene.update'
            or work.get('workClock') != 'CLOCK_THREAD_CPUTIME_ID'):
        raise ValueError('INV-175 missing or untrusted clock')
    rows = work.get('frames')
    if not isinstance(rows, list) or len(rows) != len(times) - 1:
        raise ValueError('INV-175 need exactly one work record per SpriteKit interval')
    samples = []
    for i, row in enumerate(rows):
        tick = stamps[i]['tick']
        wall = (times[i+1] - times[i])*1000
        if (not isinstance(row, dict) or type(row.get('index')) is not int or row['index'] != i
                or type(row.get('tick')) is not int or row['tick'] != tick
                or not number(row.get('wallMS')) or not math.isclose(row['wallMS'], wall, rel_tol=1e-10)
                or not number(row.get('appMS')) or row['appMS'] <= 0
                or not isinstance(row.get('spans'), list)):
            raise ValueError(f'INV-175 invalid or mismatched frame {i}')
        intervals = []
        named = {}
        phases = {}
        for span in row['spans']:
            if (not isinstance(span, dict) or span.get('thread') != 'main'
                    or type(span.get('tick')) is not int or span['tick'] != tick
                    or not isinstance(span.get('name'), str) or not span['name'].strip()
                    or not number(span.get('startMS')) or not number(span.get('endMS'))
                    or not 0 <= span['startMS'] <= span['endMS']):
                raise ValueError(f'INV-175 invalid main-thread measurement at frame {i}')
            start, end, name = span['startMS'], span['endMS'], span['name']
            if name in PHASES:
                if name in phases:
                    raise ValueError(f'INV-175 duplicate phase {name} at frame {i}')
                phases[name] = (start, end)
            named[name] = max(named.get(name, 0), end - start)
            intervals.append((start, end))
        if len(phases) != len(PHASES):
            raise ValueError(f'INV-175 missing update, action, physics, render or callback phase at frame {i}')
        update, actions, physics, render, between = (phases[name] for name in PHASES)
        if not (update[0] == 0 and update[1] == actions[0] == render[0]
                and actions[1] == physics[0] and physics[1] == render[1] == between[0]
                and between[1] == row['appMS']):
            raise ValueError(f'INV-175 phase boundaries disagree at frame {i}')
        # Rendering encloses actions and physics. Merge all nested work without
        # double counting. A complete main-thread CPU timeline must cover [0, appMS].
        covered = 0
        for start, end in sorted(intervals):
            if start > covered:
                raise ValueError(f'INV-175 gap in recorded CPU work at frame {i}')
            covered = max(covered, end)
        if covered != row['appMS']:
            raise ValueError(f'INV-175 inconsistent main-thread total at frame {i}')
        samples.append(Sample(i, tick, times[i]-times[0], wall, covered, named))
    return samples


@dataclass(frozen=True)
class Summary:
    p95: float
    peak: float
    stalls: int
    pauses: int
    longest: float

    def require_budget(self):
        if self.p95 > 16.7 or self.peak > 33:
            raise ValueError(f'INV-173 app work over budget · p95 {self.p95:.6f} ms, '
                             f'peak {self.peak:.6f} ms, {self.stalls} frames over 33 ms')


def grade(samples):
    if not samples:
        raise ValueError('INV-173 no frame work to grade')
    app = sorted(row.app for row in samples)
    pauses = [row.wall for row in samples if row.classification == 'host pause']
    return Summary(app[math.ceil(len(app)*.95)-1], max(app), sum(value > 33 for value in app),
                   len(pauses), max(pauses, default=0))


def top_spans(sample):
    """Rank individual CPU spans. Parent and child durations overlap."""
    top = sorted(sample.named.items(), key=lambda pair: -pair[1])[:6]
    return ', '.join(f'{name} {ms:.6f} ms' for name, ms in top)


def check(stamps, work, output=None):
    samples = validate(stamps, work)
    if output is not None:
        writer = csv.writer(output, lineterminator='\n')
        writer.writerow(['index', 'tick', 'seconds', 'wall_ms', 'app_ms', 'classification', *PHASES])
        for s in samples:
            writer.writerow([s.index, s.tick, s.elapsed, s.wall, s.app, s.classification,
                             *(s.named[name] for name in PHASES)])
    stats = grade(samples)
    print(f'INV-175 {len(samples)} complete CPU timelines with render preparation')
    print(f'INV-161 {stats.pauses} host pauses, longest {stats.longest:.3f} ms, '
          f'{stats.stalls} app stalls')
    print(f'INV-173 app p95 {stats.p95:.3f} ms, peak {stats.peak:.3f} ms')
    for row in samples:
        if row.classification == 'app stall':
            print(f'INV-203 frame {row.index} tick {row.tick} app {row.app:.6f} ms '
                  f'wall {row.wall:.6f} ms · {top_spans(row)}')
    stats.require_budget()
    return samples
