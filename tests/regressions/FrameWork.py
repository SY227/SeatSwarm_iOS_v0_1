"""INV-174 synthetic controls on the same validators used for simulator and device captures."""
from contextlib import redirect_stdout
from pathlib import Path
import copy
import io
import json
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / 'ci'))
import device_trace
import frame_work
import performance
import release_metrics
import stress


def fixture(app, gap, phase='Frame update', count=360, step=1/60):
    # Enough ordinary frames that p95 alone cannot catch an isolated app stall.
    times = [n * step for n in range(count+1)]
    times.append(times[-1] + gap / 1000)
    stamps = [dict(frame=t, tick=i) for i, t in enumerate(times)]
    frames = []
    for i, (a, b) in enumerate(zip(times, times[1:])):
        duration = app if i == len(times) - 2 else 3
        spans = []
        u = duration if phase == 'Frame update' else 0
        r = u + (duration if phase == 'SKView render preparation' else 0)
        for name, start, end in [('Frame update', 0, u), ('Evaluate actions', u, u),
                                 ('Physics and constraints', u, r), ('SKView render preparation', u, r),
                                 ('Main between callbacks', r, duration)]:
            spans.append(dict(name=name, thread='main', tick=i, startMS=start, endMS=end))
        frames.append(dict(index=i, tick=i, wallMS=(b - a)*1000, appMS=duration, spans=spans))
    return stamps, dict(clock='SKScene.update', workClock='CLOCK_THREAD_CPUTIME_ID', frames=frames)


def reject(operation):
    try:
        operation()
    except ValueError:
        return
    raise AssertionError('Unexpected acceptance of invalid simulator evidence')


def capture_paths():
    """Exercise both native runners and the aggregate reader on disposable synthetic observations."""
    for app in (3, 40):
        stamps, work = fixture(app, 500, 'SKView render preparation', count=604, step=.5)
        for name in ['list', 'ring', 'audio']:
            work['frames'][0]['spans'].append(dict(name=name, thread='main', tick=0, startMS=1, endMS=2))
        crowd = dict(stamps=stamps, riders=200, signs=48, warmup=2, seconds=300.5, frameMS=[500]*601,
                     layoutUS=[1]*601, selections=606, voiceRequests=606, layouts=606,
                     pairs=[dict(selection=i+1, sample=i, phase=i, before=i, after=i+1) for i in range(606)])
        # The app stall is in the very last interval, outside the five fixed
        # wall windows. Cropping either CPU trace must break this test.
        tasks = {name: dict(count=1, max=1, over33=0) for name in
                 ('list', 'ring', 'audio', 'audioWait', 'landRequest', 'Stage entry')}
        counters = dict(staleCues=0, missesDuringPlay=0, rendersDuringPlay=0, playersDuringPlay=0,
                        mixCalm=3, mixDucked=2, duckAttack=2, duckRelease=2)
        timing = dict(clock='SKScene.update', counters=counters, tasks=tasks, audioWait=[1],
                      peakRSSBytes=1024, over2ms=[])
        with tempfile.TemporaryDirectory() as folder, redirect_stdout(io.StringIO()):
            root = Path(folder)
            report = release_metrics.Report(root)
            for filename, data in [('Performance.json', stamps), ('FrameWork.json', work),
                                   ('ClarityTiming.json', timing), ('source.json', report.source),
                                   ('Prewarm.json', dict(stages=list(range(1,49)), counters=counters))]:
                (root/filename).write_text(json.dumps(data))
            profile = root/'Performance.json'
            trace = frame_work.load(profile)
            checks = [lambda: performance.check(stamps, trace, io.StringIO()),
                      lambda: stress.evaluate(crowd, 300, trace, io.StringIO())]
            for operation in checks:
                if app > 33:
                    reject(operation)
                else:
                    operation()
            report.inspect(profile, concert=True)
            if any(report.missing.values()) or bool(report.failed[173]) != (app > 33):
                raise AssertionError('Combined report did not enforce CPU budget')
            if bool(report.failed[187]) != (app > 33):
                raise AssertionError('The music gate must include the complete CPU profile')
            if app <= 33:
                summary=frame_work.grade(frame_work.validate(stamps, work))
                for key in ('mixCalm','mixDucked','duckAttack','duckRelease'):
                    broken=dict(counters)
                    del broken[key]
                    reject(lambda: release_metrics.validate_mix(dict(timing,counters=broken),True,summary))
                for key in ('mixUnsafe','staleCues','missesDuringPlay','rendersDuringPlay'):
                    broken=dict(counters)
                    broken[key]=1
                    reject(lambda: release_metrics.validate_mix(dict(timing,counters=broken),True,summary))
                reject(lambda: release_metrics.validate_mix(dict(timing,audioWait=[151]),True,summary))
            if app <= 33 and any(report.failed.values()):
                raise AssertionError(report.failed)
    print('INV-187 mix controls PASS · missing telemetry, unsafe gains, drops, deadlines and late art rejected')
    print('INV-174 integration PASS · concert, stress and aggregate accept only in-budget CPU traces')


def main():
    for key, cpu, wall, name in [('a', 40, 40, 'Frame update'),
                                  ('b', 40, 40, 'SKView render preparation'),
                                  ('d', 45, 300, 'Frame update')]:
        stats = frame_work.grade(frame_work.validate(*fixture(cpu, wall, name)))
        assert stats.peak == cpu and stats.pauses == 0 and stats.p95 == 3
        reject(stats.require_budget)
        print(f'INV-174 ({key}) PASS · CI rejected {cpu} ms of {name} in a {wall} ms interval')

    stamps, trace = fixture(3, 300)
    stats = frame_work.grade(frame_work.validate(stamps, trace))
    stats.require_budget()
    assert stats.pauses == 1 and round(stats.longest, 6) == 300 and stats.peak == 3
    print('INV-174 (c) PASS · CI reported a 300 ms host pause with 3 ms of app work')

    with tempfile.TemporaryDirectory() as folder:
        folder = Path(folder)
        frames, signs = folder/'frames.csv', folder/'signposts.csv'
        # Extend (c) at 60 Hz to satisfy the physical check's 302-second minimum.
        times = [row['frame'] for row in stamps]
        times.extend([times[-1] + i/60 for i in range(1, 18001)])
        frames.write_text('seconds\n'+''.join(f'{t:.9f}\n' for t in times))
        signs.write_text('start_seconds,end_seconds,name\n6,6.003,Frame update\n')
        if device_trace.verify(frames, signs, folder/'hitches.csv', 'iPhone synthetic fixture'):
            raise AssertionError('INV-85 incorrectly excused a 300 ms hardware interval')
    print('INV-174 (e) PASS · INV-85 rejected the same host-pause fixture on the device path')

    nested = copy.deepcopy(trace)
    nested['frames'][-1]['spans'].append(dict(name='Landing effects', tick=360, thread='main',
                                               startMS=1, endMS=3))
    assert frame_work.grade(frame_work.validate(stamps, nested)).peak == 3
    # Any hidden stall, invalid clock, missing phase, time gap or untrusted record must fail closed.
    for mutate in (lambda t: t.update(workClock='wall'),
                   lambda t: t['frames'].pop(),
                   lambda t: t['frames'][-1].update(index=0),
                   lambda t: t['frames'][-1].update(tick=0),
                   lambda t: t['frames'][-1].update(wallMS=5),
                   lambda t: t['frames'][-1].update(appMS=0),
                   lambda t: t['frames'][-1]['spans'].pop(3),
                   lambda t: t['frames'][-1]['spans'][3].update(startMS=0),
                   lambda t: t['frames'][-1]['spans'].append(t['frames'][-1]['spans'][3]),
                   lambda t: t['frames'][-1]['spans'][0].update(thread='audio'),
                   lambda t: t['frames'][-1]['spans'][0].update(tick=0),
                   lambda t: t['frames'][-1]['spans'][0].update(startMS=1),
                   lambda t: t['frames'][-1]['spans'][0].update(endMS=45),
                   lambda t: t['frames'][-1]['spans'][0].update(endMS=float('nan'))):
        damaged = copy.deepcopy(trace)
        mutate(damaged)
        reject(lambda: frame_work.validate(stamps, damaged))
    # A sustained p95 regression must fail without any single frame exceeding 33 ms.
    sustained = frame_work.validate(*fixture(17, 20))[-1]
    reject(frame_work.grade([sustained]*100).require_budget)
    # No warm-up, split, callback boundary or long gap can hide the peak.
    peak = frame_work.validate(*fixture(40, 300, 'Main between callbacks'))[-1]
    reject(frame_work.grade([peak]+frame_work.validate(stamps, trace)).require_budget)
    print('INV-174 controls PASS · corrupt and omitted records rejected, nested work counted once')
    capture_paths()


if __name__ == '__main__':
    main()
