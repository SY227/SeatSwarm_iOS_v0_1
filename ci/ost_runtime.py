#!/usr/bin/env python3
"""Audit the native soundtrack profiles. Linux can grade artifacts but cannot collect them."""
import argparse
import json
import os
import math
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

import frame_work
import profile_source
import release_metrics as metrics

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / '.ios-build'
LATEST = BUILD / 'ost-runtime-latest'
RUSH = BUILD / 'ost-swarm/A/rush'
VENUES = 'bus cafe theater wedding ferry concert'.split()
PLAYER = {
    'A': '890b06148efb89f6ebf8b23f91a5cda5e7bbf52ee1035b905b68efc4e9259071',
    'B': '5f0dc350f7ddb9b7ac85b13526301ff7e7b01d0a3338e863b391969f19a34f64',
    'C': '15941cac22343afafec806d966b6e3689d82005d7441b629b7a2adb93931c8f7',
}


def diagnostics(folder, simulator):
    pid = metrics.launch_pid(folder)
    # Use the PID from this launch. The prewarm process has a different PID.
    predicate = ('process == "SeatSwarm" AND '
                 '(category ==[c] "carc" OR eventMessage CONTAINS[c] "[carc]" OR '
                 'eventMessage CONTAINS[c] "rate-limit" OR eventMessage CONTAINS[c] "rateLimit=")')
    # Each short route launches once. Query only its lifetime plus clock granularity.
    elapsed = time.time() - (folder/'launch.log').stat().st_mtime
    age = str(max(1, int(elapsed // 60) + 2)) + 'm'
    raw = subprocess.check_output(['xcrun', 'simctl', 'spawn', simulator, 'log', 'show',
                                   '--style', 'json', '--info', '--last', age, '--predicate', predicate],
                                  timeout=60, text=True)
    # For some OS versions the filter and log level precede the JSON array.
    while raw.lstrip().startswith(('Filtering ', 'Skipping ')):
        raw = raw.lstrip().partition('\n')[2]
    entries = json.loads(raw)
    if not isinstance(entries, list):
        raise ValueError('Unexpected simulator log format')
    entries = [row for row in entries if row['processID'] == pid]
    (folder/'coreaudio.json').write_text(json.dumps(dict(pid=pid, entries=entries), indent=2)+'\n')
    count = metrics.rate_check(folder)
    print(f'Core Audio PID {pid} · known diagnostics {count}, unknown 0')


def route(trace, name):
    rush = name == 'rush'
    events, stamps = trace['events'], trace['stamps']
    scheduled = [60, 180, 240, 360] + ([] if rush else [420])
    times = frame_work.frame_times(stamps)
    ticks = [x['tick'] for x in stamps]
    if (trace['name'] != name or trace['seed'] != 227 or trace['committed'] != 1
            or len(events) != len(scheduled) or times[-1] - times[0] < 6
            or not all(goal <= actual < goal+60 for actual, goal in zip(events, scheduled))
            or ticks[0] > 60 or sorted(ticks) != ticks or ticks[-1] < events[3]+24
            or trace['ticks'] < ticks[-1]):
        raise ValueError('Wrong route, missing landing, or incomplete live sample')
    if rush:
        remaining = trace['remaining']
        if (not trace['solved'] or not 1 <= trace['stage'] <= 8 or remaining <= 0
                or remaining + trace['ticks'] not in (1080, 1200)):
            raise ValueError('Rush wave missing its running clock or winning move')
    elif trace['stage'] != 8*VENUES.index(name)+1 or trace['remaining'] != -1:
        raise ValueError('Campaign did not enter the expected venue')


class LosingTrial(ValueError):
    """Complete B/C trace whose measured timing loses a numeric comparison."""


def grade(timing, samples, variant):
    summary = frame_work.grade(samples)
    print(f'INV-173 app p95 {summary.p95:.3f} ms, peak {summary.peak:.3f} ms')
    if summary.peak > 33 or summary.p95 > 16.7:
        # Spans nest. Report the largest individual durations without summing them.
        for row in samples:
            if row.app > 33 or (summary.p95 > 16.7 and row.app >= summary.p95):
                top = sorted(row.named.items(), key=lambda pair: -pair[1])[:6]
                spans = ', '.join(f'{name} {ms:.6f} ms' for name, ms in top)
                print(f'INV-203 frame {row.index} tick {row.tick} app {row.app:.6f} ms '
                      f'wall {row.wall:.6f} ms · {spans}')
    metrics.spans.main_work(timing, False, samples)
    # Reject missing or malformed inputs for *all* presets. Only measured
    # wait and CPU overruns of a nonshipping trial have a separate verdict.
    try:
        metrics.validate_mix(timing, True, summary, all_moods=True)
    except ValueError as error:
        if variant != 'A' and (str(error) == 'INV-163 audio wait exceeded'
                               or str(error).startswith('INV-173 app work over budget')):
            raise LosingTrial(str(error)) from error
        raise


def report_cues(timing):
    """Join each observed wait to work on the same media clock, including fast calls."""
    requests = timing['cueTrace']
    work = timing['audioWork']
    if not work or [r['ms'] for r in requests] != timing['audioWait']:
        raise ValueError('INV-199 missing cue or audio work')
    for item in requests:
        if (item['name'] != 'audioWait' or not item['cue'] or not isinstance(item['tick'], int)
                or not math.isclose(item['ms'], (item['end'] - item['start']) * 1000, abs_tol=1e-6)):
            raise ValueError('INV-199 incomplete cue timing')
        before = [w for w in work if w['end'] <= item['end']]
        preceding = [w for w in before if w['end'] >= item['start']] or before[-1:]
        details = ', '.join(f"{w['name']} {w.get('cue','')} {w['ms']:.3f} ms" for w in preceding)
        print(f"INV-199 tick {item['tick']} {item['cue']} wait {item['ms']:.3f} ms · preceding {details or 'idle'}")


def profile(folder, variant):
    commit = profile_source.validate(folder, profile_source.current())
    source = json.loads((folder/'source.json').read_bytes())
    if source['variant'] != variant or source['player'] != PLAYER[variant]:
        raise ValueError('Wrong playback variant')
    trace = json.loads((folder/'Profile.json').read_bytes())
    timing = json.loads((folder/'ClarityTiming.json').read_bytes())
    if timing['clock'] != 'SKScene.update':
        raise ValueError('Unexpected timing source')
    route(trace, folder.name)
    if folder.name == 'rush':
        report_cues(timing)
    count = metrics.rate_check(folder)
    samples = frame_work.validate(trace['stamps'], frame_work.load(folder/'Profile.json'))
    grade(timing, samples, variant)
    print(f"{variant} {folder.name} · {len(samples)} intervals, {count} known Core Audio diagnostics, "
          f"0 unknown · {timing['counters']}")
    return commit


def capture():
    BUILD.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix='ost-runtime-', dir=BUILD))
    print('Fresh profiles', out, flush=True)
    LATEST.unlink(missing_ok=True)
    # Finish on Concert so this standalone run also reuses A.
    for case in ('stress','performance'):
        for _ in range(3):
            existing = set(BUILD.glob(case+'-*'))
            subprocess.run(['make',case], cwd=ROOT, check=True, env=dict(os.environ, STRESS_SECONDS='300'))
            folder, = set(BUILD.glob(case+'-*'))-existing
            shutil.copytree(folder, out/folder.name)
    subprocess.run(['bash','ci/ost_rush.sh',str(out),'A'], cwd=ROOT, check=True)
    return out


def mood():
    with tempfile.TemporaryDirectory() as tmp:
        binary = Path(tmp)/'mood'
        subprocess.run(['swiftc', '-D', 'AUDIO_MOOD_TESTS', 'app/Audio/AudioPolicy.swift',
                        'flow/VoiceAllocator.swift', 'tests/regressions/AudioMood.swift',
                        '-o', str(binary)], cwd=ROOT, check=True)
        subprocess.run([str(binary)], check=True)
    subprocess.run([sys.executable,'-B','ci/clarity_audio.py'], cwd=ROOT, check=True)


def audit(action, folder, rush):
    automatic = folder is None
    if automatic:
        folder = capture() if action == 'runtime' else Path(LATEST.read_text().strip())
    rush = rush or (folder/'rush' if automatic else RUSH)
    if rush.name != 'rush':
        raise ValueError('Rush Commuter trace required')
    if action == 'mix':
        mood()
    report = metrics.Report(folder)
    rc = report.summarize()
    if rc:
        return rc
    if profile(rush, 'A') != report.revision:
        raise ValueError('Rush and RG-4 profiles have different revisions')
    if automatic and action == 'runtime':
        LATEST.write_text(str(folder)+'\n')
    return 0


def controls():
    def reject(fn, *args):
        try:
            fn(*args)
        except (KeyError, ValueError):
            return
        raise AssertionError('Unexpected acceptance by '+fn.__name__)
    row = dict(name='audioWait', cue='land', tick=385, start=0.0, end=0.001, ms=1.0)
    named = dict(cueTrace=[row], audioWait=[1.0], audioWork=[dict(name='Room mix', end=0.0005, ms=0.1)])
    report_cues(named)
    for fault in [dict(cueTrace=[]), dict(audioWork=[]), dict(audioWait=[2.0]),
                  dict(cueTrace=[dict(row, cue='')]), dict(cueTrace=[dict(row, end=0.01)])]:
        reject(report_cues, dict(named, **fault))
    with tempfile.TemporaryDirectory() as d:
        folder = Path(d)
        (folder/'launch.log').write_text('ai.foxforgestudio.SeatSwarmPrototype: 17\n')
        row = dict(processID=17, processImagePath='/test/SeatSwarm', category='carc',
                   eventMessage=metrics.KNOWN_RATE)
        def data(**kw):
            (folder/'coreaudio.json').write_text(json.dumps(dict(pid=17, entries=[dict(row, **kw)])))
        data()
        if metrics.rate_check(folder) != 1:
            raise AssertionError('Known Core Audio exception missing')
        for change in [dict(processID=18),dict(category='store'),dict(processImagePath='/other'),
                       dict(eventMessage=metrics.KNOWN_RATE+' suffix'),
                       dict(eventMessage=metrics.KNOWN_RATE.replace('32hz','64hz'))]:
            data(**change)
            reject(metrics.rate_check, folder)
    trace = dict(name='rush', stage=4, seed=227, committed=1, solved=True, remaining=695,
                 ticks=385, events=[60,180,240,360], stamps=[dict(frame=0,tick=0),dict(frame=6.5,tick=385)])
    route(trace,'rush')
    for change in [dict(solved=False),dict(events=[60,120,240,360]),dict(stage=9),dict(remaining=-1)]:
        reject(route,dict(trace,**change),'rush')
    ok = dict(mixCalm=2,mixRipple=1,mixFinale=1,duckAttack=2,duckRelease=2,mixDucked=2,
              missesDuringPlay=0,playersDuringPlay=0,rendersDuringPlay=0,staleCues=0)
    timing = dict(tasks=dict(audioWait=dict(count=1),landRequest=dict(count=1,max=1)),audioWait=[1],counters=ok)
    budget = frame_work.Summary(3,5,0,0,0)
    metrics.validate_mix(timing, True, budget, True)
    for key in ok:
        reject(metrics.validate_mix, dict(timing,counters=dict(ok,**{key:0 if ok[key] else 1})), True, budget, True)
    print('OST runtime controls · rejected wrong clock, route, diagnostics, counters and missing moods')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=('runtime','mix','profile','diagnostics','controls'))
    parser.add_argument('--profiles',type=Path)
    parser.add_argument('--rush',type=Path)
    parser.add_argument('--variant', choices=list(PLAYER), default='A')
    parser.add_argument('--simulator')
    args = parser.parse_args()
    if args.action == 'controls':
        controls()
        return 0
    if args.action == 'diagnostics':
        diagnostics(args.profiles,args.simulator)
        return 0
    if args.action == 'profile':
        profile(args.profiles,args.variant)
        return 0
    title = 'INV-192' if args.action == 'runtime' else 'INV-193'
    if sys.platform != 'darwin':
        print(title, 'SKIPPED · live measurements require macOS. RG-4 grades six traces and Rush.')
        return 0
    rc = audit(args.action,args.profiles,args.rush)
    print(title, ('PASS','FAIL','BLOCKED')[rc], '· concert ×3, stress ×3 and Rush Commuter')
    return rc


if __name__ == '__main__':
    try:
        sys.exit(main())
    except LosingTrial as exc:
        print('REJECTED',exc)
        sys.exit(42)
    except FileNotFoundError as exc:
        print('BLOCKED',exc)
        sys.exit(2)
    except metrics.ERRORS + (subprocess.SubprocessError,) as exc:
        print('FAIL',exc)
        sys.exit(1)
