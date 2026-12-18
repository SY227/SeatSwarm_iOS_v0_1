"""INV-190/191. Measure the installed bank using the pinned meters and decoded PCM clock."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import os
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
try:
    import numpy as np
    from tools.audio import drive_check as drive
    from tools.ost import loop_check as loop
except ImportError as exc:
    sys.exit(f'BLOCKED OST meters require NumPy and the two original checkers: {exc}')


def require(ok, message):
    if not ok:
        raise ValueError(message)


def save(out, name, rows):
    if out is not None:
        out.mkdir(parents=True, exist_ok=True)
        with (out / name).open('w', newline='') as stream:
            writer = csv.DictWriter(stream, fieldnames=rows[0], lineterminator='\n')
            writer.writeheader()
            writer.writerows(rows)


def clipping(job):
    # Count samples before quantization, using the *same* filters and weights
    # as the R128 pass. Never truncate a mix at the shorter input's end.
    name, args, _, seconds, _ = job
    raw = subprocess.check_output([
        'ffmpeg', '-nostdin', '-xerror', '-v', 'error', '-threads', '1',
        '-filter_threads', '1', '-filter_complex_threads', '1', *args, '-f', 'f32le', '-'])
    pcm = np.frombuffer(raw, dtype='<f4').reshape(-1, 2)
    duration = len(pcm) / 32000
    require(abs(duration - seconds) < .045 and np.isfinite(pcm).all(),
            f'INV-190 invalid stereo samples for {name}')
    return duration, int(np.count_nonzero(np.abs(pcm) >= 1))


def loudness(out):
    run = subprocess.run([sys.executable, '-B', 'tools/audio/drive_check.py', '--loudness'],
                         cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    print(run.stdout, end='')
    require(run.returncode == 0 and 'Loudness passed 210 of 210' in run.stdout,
            'INV-190 Drive checks failed or incomplete')
    readings = re.findall(
        r'^(.+?) +[\d.]+s +([-\d.]+) LUFS +([-\d.]+) dBTP PASS$', run.stdout, re.M)
    results = {name: (float(level), float(peak)) for name, level, peak in readings}
    require(len(results) == 210, 'INV-190 missing or duplicated Drive readings')
    jobs = [job for job in drive.jobs() if job[-1] == (-24, -22)]
    mixes = {f'{venue} c{color} j{joy}' for venue in drive.VENUES
             for color in (.42, .61, .28) for joy in (0, .48)}
    expected = set(drive.MUSIC) | {'firstBus'} | mixes
    require(len(jobs) == len(expected) == 59 and {job[0] for job in jobs} == expected,
            'INV-190 incomplete music coverage')
    rows = []
    with ThreadPoolExecutor(3) as pool:
        for job, (duration, clipped) in zip(jobs, pool.map(clipping, jobs)):
            name = job[0]
            level, peak = results[name]
            kind = 'track' if name in drive.MUSIC else 'mix' if name in mixes else 'opening pair'
            ok = -24 <= level <= -22 and peak <= -6 and clipped == 0
            rows.append(dict(kind=kind, name=name, target_s=job[3], decoded_s=duration,
                             lufs=level, true_peak_dbtp=peak, clipped_samples=clipped,
                             result='PASS' if ok else 'FAIL'))
    save(out, 'loudness.csv', rows)
    require(all(row['result'] == 'PASS' for row in rows), 'INV-190 music level or clipping')
    print('INV-190 PASS · Drive 210/210 · tracks 22/22 · firstBus 1/1 · mixes 36/36 · 0 clipped samples')


def seam(path):
    stats = loop.analyze(path)
    checks = loop.gates(stats, drive.MUSIC[path.stem], -23)
    require(checks['INV-123'] and checks['INV-126'], f'INV-191 invalid clock or codec: {path.name}')
    return dict(name=path.stem, channel=stats['seam_channel'], wrap=stats['step'],
                step_limit=stats['p999'], last_3ms_dbfs=stats['edge_dbfs'], correlation='',
                result='PASS' if checks['INV-128'] else 'FAIL')


def loops(out):
    bars = drive.verify_phrases()
    paths = [drive.DRIVE / (name + '.m4a') for name in drive.MUSIC if not name.startswith('sting-')]
    require(len(paths) == 16 and len(bars) == 6, 'INV-191 incomplete inventory')
    with ThreadPoolExecutor(3) as pool:
        rows = list(pool.map(seam, paths))
    # Preserve drive_check's quote test and log the unrounded correlations.
    drive.verify_quotes(bars)
    for venue, bar in bars.items():
        name = 'sting-' + venue
        corr = loop.quote(drive.DRIVE / f'color-{venue}.m4a', drive.DRIVE / (name + '.m4a'), 2 * bar)
        rows.append(dict(name=name, channel='', wrap='', step_limit='', last_3ms_dbfs='',
                         correlation=corr, result='PASS' if corr > .6 else 'FAIL'))
    save(out, 'loops.csv', rows)
    failures = [row['name'] for row in rows if row['result'] != 'PASS']
    require(not failures, f'INV-191 failed: {failures}')
    print('INV-191 PASS · loops 16/16 · sting quotes 6/6')


def mutants(out):
    # Test the signal gates independently of the hash guard. Only temporary
    # controls are encoded. Their presentation lengths stay unchanged.
    with TemporaryDirectory(prefix='seat-negative-') as folder:
        def encode(name, filters):
            path = Path(folder) / (name + '.m4a')
            subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-xerror',
                            '-i', str(drive.DRIVE / path.name), *filters,
                            '-c:a', 'aac', '-b:a', '64k', str(path)], check=True)
            return path

        hot = encode('sting-ferry', ['-af', 'volume=4dB'])
        job = next(j for j in drive.jobs() if j[0] == hot.stem)
        altered = [str(hot) if arg == str(drive.DRIVE / hot.name) else arg for arg in job[1]]
        require(drive.meter(job), 'INV-190 clean control failed')
        stats = loop.analyze(hot)
        require(stats['duration_s'] == job[3] and stats['lufs'] > -22 and
                not drive.meter((hot.stem, altered, *job[2:])), 'INV-190 +4 dB escaped')
        # End on the active phrase at 19 s instead of the written final fade.
        cut = encode('opening', ['-filter_complex',
            '[0:a]asplit=2[a][b];[a]atrim=0:29,asetpts=PTS-STARTPTS[body];'
            '[b]atrim=18:19,asetpts=PTS-STARTPTS[tail];[body][tail]concat=n=2:v=0:a=1'])
        edge = seam(cut)
        require(seam(drive.DRIVE / cut.name)['result'] == 'PASS', 'INV-191 clean control failed')
        require(edge['last_3ms_dbfs'] > -45 and edge['result'] == 'FAIL', 'INV-191 hard cut escaped')
        rows = [dict(gate='INV-190', file=hot.name, change='+4 dB', observed=stats['lufs'],
                     unit='LUFS', result='REJECTED'),
                dict(gate='INV-191', file=cut.name, change='hard cut', observed=edge['last_3ms_dbfs'],
                     unit='dBFS last 3 ms', result='REJECTED')]
    save(out, 'mutants-levels.csv', rows)
    for row in rows:
        print('{gate} PASS · rejected {change} on {file} ({observed} {unit})'.format(**row))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    commands = dict(loudness=loudness, loops=loops, mutants=mutants)
    parser.add_argument('command', choices=commands)
    parser.add_argument('--out', type=Path, help='Save measured CSV evidence in this directory')
    args = parser.parse_args()
    os.environ['LC_ALL'] = 'C'
    try:
        commands[args.command](args.out)
    except FileNotFoundError as exc:
        sys.exit(f'BLOCKED {args.command} · {exc}')
    except (ValueError, AssertionError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f'FAIL {args.command} · {exc}')
