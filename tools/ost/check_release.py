#!/usr/bin/env python3
"""OST v2 evidence check. Run after make ost-fresh and make ost-check.

--hashes prints the three report references. The regular check never updates
the evidence it is testing. An approval applies only to the exact audition WAV.
"""
import argparse
import csv
from hashlib import sha256
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
OST = ROOT / 'docs/ost'
RECORD = ROOT / 'docs/evidence/ost-v2'
REPORT = ROOT / 'docs/Verification-OST-v2.md'
BEFORE = RECORD / 'acceptance-before.csv'
BASE_HASH = '64dd9f1c9c47060ae65a8fff80d443340c460473a0e043c28c6e03e1e0185ad5'
LINKS = (OST/'SeatSwarm_Suno_Prompt_Book.pdf', OST/'acceptance.csv', OST/'takes.csv')


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(file):
    return sha256(file.read_bytes()).hexdigest()


def installed():
    """An audition sheet cannot authorize replacement of an installed file."""
    # D91 historical entry
    if (ROOT / 'ci/unlock_scope.py').is_file():
        # Replay the v1 audition only. release() still checks the live files and SHA256SUMS.
        sys.path.insert(0, str(ROOT / 'ci'))
        from unlock_scope import projection
        with projection() as old:
            subprocess.run([sys.executable, '-B', '-c', 'from check_release import installed; installed()'],
                           cwd=old/'tools/ost', check=True)
        return
    # D91 end entry
    require(digest(BEFORE) == BASE_HASH, 'Retain the original Build 6 acceptance measurements')
    with BEFORE.open(encoding='utf-8', newline='') as stream:
        baseline = {row['file']: row['sha256'] for row in csv.DictReader(stream)}
    sound = ROOT / 'app/Assets/Sound'
    live = {p.relative_to(sound).as_posix(): digest(p) for p in sound.rglob('*')
            if p.is_file() and p != sound/'Drive/manifest.json'}
    require(live.keys() == baseline.keys(), 'Review added or removed sounds under D44')
    changed = {n for n in live if live[n] != baseline[n]}
    frown = 'Six/hmm.wav'
    if not changed:
        print('Build 6 audio intact. The audition is separate. Installed INV-110 remains open.')
        return
    # The judgment must be recorded in the results column of the LT-2 row.
    # A statement of criteria or a pending trial does not constitute evidence.
    if frown in changed:
        require(live[frown] == digest(OST/'audition/hmm.wav'), 'Unreviewed frown')
        lines = (OST/'listening.md').read_text(encoding='utf-8').splitlines()
        lt2 = [s.split('|')[3].strip() for s in lines if s.startswith('| LT-2 |') and s.count('|') == 4]
        require(len(lt2) == 1 and re.match(r'PASS\b', lt2[0]) and live[frown] in lt2[0],
                'D44 requires device LT-2 PASS and the tested WAV SHA-256 in the result cell')
    # Match every installed byte and meter with the passing sheet. In particular
    # the original loud frown cannot be masked by an overlay on a changed build.
    subprocess.run([sys.executable, '-B', 'tools/ost/measure.py', '--baseline',
                    '--output', 'docs/ost/acceptance.csv', '--check'], cwd=ROOT, check=True)
    print('Installed replacement checks passed for', ', '.join(sorted(changed)))


def release():
    report = REPORT.read_text(encoding='utf-8')
    for i in range(100, 120):
        require(re.search(rf'\bINV-{i}\b', report), f'Missing INV-{i} in the verification report')
    for path in LINKS:
        require(digest(path) in report, f'Stale report entry for {path.name}. Review --hashes.')
    for i in range(37, 46):
        require(f'D{i}' in (ROOT/'docs/decisions.md').read_text(encoding='utf-8'),
                f'Missing decision D{i}')
    before = (RECORD/'baseline.log').read_text(encoding='utf-8')
    after = (RECORD/'final.log').read_text(encoding='utf-8')
    require('70/71 rows PASS' in before and 'FAIL Six/hmm.wav' in before, 'Incomplete original log')
    require('71/71 rows PASS' in after and '0 collisions, 0 findings' in after
            and not re.search('^FAIL', after, re.M), 'Incomplete final log')
    with (ROOT/'SHA256SUMS').open(encoding='utf-8') as index:
        hashes = {name: value for value,name in [s.rstrip('\n').split('  ', 1) for s in index]}
    paths = [REPORT, ROOT/'docs/decisions.md']
    for folder in (OST, RECORD, ROOT/'tools/ost'):
        paths += [p for p in folder.rglob('*') if p.is_file()
                  and not set(p.parts).intersection({'__pycache__','.DS_Store'})]
    for p in paths:
        name = p.relative_to(ROOT).as_posix()
        require(p.stat().st_size and hashes.get(name) == digest(p), f'Missing or stale SHA256SUMS entry for {name}')
    print('OG-7 verified the report, input hashes, logs and OST checksums.')


if __name__ == '__main__':
    arg = argparse.ArgumentParser(description=__doc__)
    arg.add_argument('--hashes', action='store_true', help='Print Markdown for the verification report')
    if arg.parse_args().hashes:
        print('~~~text')
        for p in LINKS:
            print(f'{digest(p)}  {p.relative_to(ROOT)}')
        print('~~~')
    else:
        try:
            installed()
            release()
        except (ValueError, OSError, subprocess.CalledProcessError) as exc:
            sys.exit(f'OST evidence failed. {exc}')
