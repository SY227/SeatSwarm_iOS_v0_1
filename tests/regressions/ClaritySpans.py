"""Validate actual simulator work against the same run's SpriteKit timestamps."""
from pathlib import Path
import json
import math
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'ci'))
import frame_work
from frame_work import frame_times
from stress import pair_layouts


def wall_overlap(times, spans):
    """Keep the Build 9 overlap calculation as a raw diagnostic. It cannot identify CPU consumption."""
    intervals = []
    for row in spans:
        a, b = row['start'], row['end']
        if (not row['name'] or not row['thread'] or not isinstance(row['tick'], int)
                or not math.isfinite(a) or not math.isfinite(b) or b <= a
                or not math.isclose(row['ms'], (b - a) * 1000, rel_tol=1e-8)):
            raise ValueError('INV-161 invalid named span')
        if row['thread'] == 'main':
            intervals.append((a, b, row['name']))
    unnamed = []
    total = 0
    for a, b in zip(times, times[1:]):
        if a-times[0] < 2 or a-times[0] >= 302 or (b-a)*1000 <= 33:
            continue
        total += 1
        # No summing overlapping work and no audio-worker queue wait credited as main work.
        overlap, name = max(((min(b, end) - max(a, start), name) for start, end, name in intervals),
                            default=(0, 'none'))
        if overlap < (b-a)/2:
            unnamed.append((round(a, 6), round((b - a)*1000, 3)))
        else:
            print(f'{a:.6f}  {(b-a)*1000:.3f} ms  {name}  {100*overlap/(b-a):.1f}%')
    print(f'Wall diagnostic · {len(unnamed)} of {total} long frames lacked 50% wall overlap')
    return unnamed


def attribution(times, spans, samples):
    wall_overlap(times, spans)
    if len(times) != len(samples) + 1:
        raise ValueError('INV-161 incomplete wall and CPU pairing')
    for s in samples:
        if s.wall > 33 or s.app > 33:
            print(f'frame {s.index} · {s.classification} · wall {s.wall:.3f} ms · app {s.app:.3f} ms')
    frame_work.grade(samples).require_budget()


def inventory(report, audit=False):
    counters = report['counters']
    if audit and report['stages'] != list(range(1, 49)):
        raise ValueError('INV-162 missing stage in entry audit')
    for key in ('missesDuringPlay', 'rendersDuringPlay'):
        if counters[key] != 0:
            raise ValueError(f'{key} = {counters[key]}')


def player_pool(report):
    builds = report['counters']['playersDuringPlay']
    if builds != 0:
        raise ValueError(f'INV-163 built {builds} players during play')


def audio(report, concert):
    player_pool(report)
    samples = report['audioWait']
    stats = report['tasks']
    if not samples or len(samples) != stats['audioWait']['count'] or any(
            not math.isfinite(value) or value < 0 for value in samples):
        raise ValueError('INV-163 missing or invalid cue waits')
    p99 = sorted(samples)[math.ceil(.99 * len(samples))-1]
    print(f"INV-163 {len(samples)} cues, wait p99 {p99:.3f} ms, max {max(samples):.3f} ms, "
          f"dropped {report['counters']['staleCues']}")
    if p99 > 50 or max(samples) > 150 or report['counters']['staleCues']:
        raise ValueError('INV-163 audio wait exceeded')
    if concert:
        landing = stats['landRequest']
        if not landing['count'] or not 0 <= landing['max'] <= 1000 / 60:
            raise ValueError('INV-163 landing cue absent or late')
        print(f"INV-163 {landing['count']} land requests, maximum {landing['max']:.3f} ms")


def main_work(data, concert, samples):
    stats = data['tasks']
    bad = []
    for name in (('list', 'ring', 'audio') if concert else ('audio',)):
        if name not in stats or stats[name]['count'] == 0:
            bad.append('No recorded '+name+' spans')
            continue
        x = stats[name]
        cpu = [s.named[name] for s in samples if name in s.named]
        if not cpu or max(cpu) > 33:
            bad.append(name)
        print(f"{name} · {x['count']} spans, wall max {x['max']:.3f} ms, "
              f"{x['over33']} wall spans over 33 ms, main-thread CPU max {max(cpu, default=0):.3f} ms")
    if bad:
        raise ValueError('Main thread regression · '+', '.join(bad))


def check(path):
    data = json.loads(path.read_bytes())
    if data['clock'] != 'SKScene.update':
        raise ValueError('INV-160 wrong profile clock')
    if path.name == 'Prewarm.json':
        inventory(data, audit=True)
        player_pool(data)
        print('INV-162 48 interactive entries, no play-time misses or rendering.')
        return
    concert = path.with_name('Performance.json').exists()
    profile = path.with_name('Performance.json' if concert else 'StressProfile.json')
    row = json.loads(profile.read_bytes())
    stamps = row if concert else row['stamps']
    times = frame_times(stamps)
    samples = frame_work.validate(stamps, frame_work.load(path))
    bad = []
    for fn, args in [(main_work, (data, concert, samples)), (attribution, (times, data['over2ms'], samples)),
                     (inventory, (data,)), (audio, (data, concert))]:
        try:
            fn(*args)
        except (ValueError, KeyError) as exc:
            bad.append(str(exc))
    if bad:
        raise ValueError('Profile regression · '+', '.join(bad))


def self_test():
    def reject(fn, *args):
        try:
            fn(*args)
        except ValueError:
            return
        raise AssertionError('Accepted invalid ' + fn.__name__)

    reject(frame_times, [1.0, 2.0])
    reject(frame_times, [{'frame': 1, 'tick': 1}, {'frame': 1, 'tick': 2}])
    span = dict(start=2.01, end=2.04, ms=30, thread='main', tick=7, name='Landing effects')
    t = [0, 2, 2.04]
    assert not wall_overlap(t, [span])
    assert wall_overlap(t, [dict(span, thread='audio')])
    assert wall_overlap(t, [dict(span, end=2.02, ms=10)])
    reject(attribution, t, [span], [])
    report = dict(tasks={'audioWait': {'count': 100}, 'landRequest': {'count': 1, 'max': 1}},
                  counters=dict(staleCues=0, missesDuringPlay=0, rendersDuringPlay=0, playersDuringPlay=0))
    audio(dict(report, audioWait=[50]*99+[150]), True)
    reject(audio, dict(report, audioWait=[51]*100), True)
    reject(audio, dict(report, audioWait=[1]*99+[151]), True)
    reject(inventory, dict(report, counters=dict(report['counters'], rendersDuringPlay=1)))
    a = dict(selection=1, sample=0, phase=0, before=0, after=1)
    b = dict(selection=2, sample=2, phase=2, before=1, after=1)
    row = dict(selections=2, layouts=1, pairs=[a, b])
    pair_layouts(row, [0, .48, 1.01])
    reject(pair_layouts, row, [0, .48, .50])
    reject(pair_layouts, dict(row, pairs=[a, dict(b, sample=1)]), [0, .48, 1.01])
    reject(pair_layouts, dict(row, pairs=[a, dict(b, phase=1)]), [0, .48, .51])
    reject(pair_layouts, dict(row, pairs=[a, a]), [0, .48, 1.01])
    print('INV-160…164 validator fixtures complete. Simulator measurements remain separate.')


if __name__ == '__main__':
    try:
        if sys.argv[1] == '--self-test':
            self_test()
        else:
            check(Path(sys.argv[1]))
    except (OSError, ValueError, KeyError, TypeError) as e:
        sys.exit(str(e))
