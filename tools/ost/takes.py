"""INV-116 / OG-5. Validate the take register without creating or deleting audio."""

import argparse
import csv
from datetime import date
from decimal import Decimal
from hashlib import sha256
import json
from pathlib import Path
import re
import sys


ROOT = Path(__file__).resolve().parents[2]
OST = ROOT / 'docs/ost'
SOUND = ROOT / 'app/Assets/Sound'
ORIGINAL = ROOT / 'docs/evidence/ost-v2/music-before.json'
# Snapshot of the 22 Build 6 tracks at b676fbc, independent of the editable manifest.
PIN = 'cc0f66169fcd478736de8d98564b46223828d1460f8c19ed4d631394698ea0ec'
FIELDS = ('cue take file language date suno_id styles_sha256 listening_notes screen '
          'duration_s bpm lufs true_peak_dbtp quote_corr decision reason sha256').split()


def require(test, reason):
    if not test:
        raise ValueError(reason)


def read_csv(path):
    with path.open(encoding='utf-8-sig', newline='') as source:
        return list(csv.DictReader(source, strict=True))


def snapshot():
    data = ORIGINAL.read_bytes().replace(b'\r\n', b'\n')
    require(sha256(data).hexdigest() == PIN, 'Build 6 snapshot changed')
    return json.loads(data)


def number(row, field):
    value = Decimal(row[field])
    require(value.is_finite(), f"{row['cue']} {field} must be finite")
    return value


def check(base, delivered, rows, sheet):
    slots, ids = {}, set()
    for row in rows:
        require(list(row) == FIELDS and None not in row.values(), 'Bad field names or incomplete CSV row')
        row = {k: v.strip() for k, v in row.items()}
        cue, take = row['cue'], row['take']
        require(cue in base and take in ('A', 'B', 'C'), f'Unexpected slot {cue} {take}')
        require(row['file'] == base[cue]['file'], f'Wrong destination for cue {cue}')
        require((cue, take) not in slots, f'Duplicate slot {cue} {take}')
        slots[cue, take] = row
    require(len(slots) == 3 * len(base), 'Need one A, B and C slot per cue')

    changed = []
    for cue, original in base.items():
        changed_file = delivered[cue] != original['sha256']
        takes = [slots[cue, letter] for letter in 'ABC']
        if not any(r[field] for r in takes for field in FIELDS[3:]):
            require(not changed_file, f'Cue {cue} was replaced without takes')
            continue

        for r in takes:
            name = cue + r['take']
            for field in FIELDS[3:]:
                if field != 'quote_corr':
                    require(r[field], f'{name} needs {field}')
            require(r['language'] in ('en', 'zh-Hant'), f'{name} needs one Styles language')
            require(date.fromisoformat(r['date']).isoformat() == r['date'], f'{name} needs YYYY-MM-DD')
            require(r['suno_id'] not in ids, f'{name} repeats a Suno take ID')
            ids.add(r['suno_id'])
            for field in ('styles_sha256', 'sha256'):
                require(re.fullmatch('[0-9a-f]{64}', r[field]), f'{name} invalid {field}')
            for field in ('duration_s', 'bpm'):
                require(number(r, field) > 0, f'{name} invalid {field}')
            for field in ('lufs', 'true_peak_dbtp'):
                number(r, field)
            if original['file'].startswith('Drive/sting-'):
                require(-1 <= number(r, 'quote_corr') <= 1, f'{name} invalid quote correlation')
            else:
                require(not r['quote_corr'], f'{name} only stings have quote correlations')
            require(r['screen'] in ('PASS', 'FAIL'), f'{name} needs a screening result')
            require(r['decision'] in ('kept', 'deleted'), f'{name} needs a decision')

        require(len({(r['language'], r['styles_sha256']) for r in takes}) == 1,
                f'Cue {cue} needs one identical prompt across A, B and C')
        kept = [r for r in takes if r['decision'] == 'kept']
        require(len(kept) == int(changed_file), f'Cue {cue} needs exactly one kept take per replacement')
        if not changed_file:
            continue
        changed.append(cue)
        winner = kept[0]
        require(winner['screen'] == 'PASS', f'{cue} winner failed screening')
        require(winner['sha256'] == delivered[cue], f'{cue} winner differs from the audio on disk')
        require(number(winner, 'bpm') == original['bpm'], f'{cue} wrong tempo')
        expected = Decimal(180 * original['bars']) / original['bpm']
        require(abs(number(winner, 'duration_s') - expected) <= Decimal('0.05'), f'{cue} wrong duration')
        require(-24 <= number(winner, 'lufs') <= -22, f'{cue} outside music loudness band')
        require(number(winner, 'true_peak_dbtp') <= -6, f'{cue} peak above limit')
        if winner['quote_corr']:
            require(number(winner, 'quote_corr') > Decimal('0.6'), f'{cue} weak quote')
        matching = [m for m in sheet if m['cue'] == cue]
        require(len(matching) == 1, f'{cue} requires a unique acceptance row')
        m = matching[0]
        require(m['result'] == 'PASS' and m['sha256'] == delivered[cue] and m['file'] == original['file'],
                f'{cue} requires current passing acceptance evidence')
        for field in ('duration_s', 'lufs', 'true_peak_dbtp', 'quote_corr'):
            if winner[field]:
                require(number(winner, field) == number(m, field), f'{cue} {field} differs from acceptance')
    return changed


def self_test():
    """In-memory examples only. No file is written."""
    base = {'04': {'file': 'Drive/sting-bus.m4a', 'sha256': '0'*64, 'bars': 2, 'bpm': 90}}
    rows = [dict.fromkeys(FIELDS, '') for _ in 'ABC']
    for r, letter in zip(rows, 'ABC'):
        r.update(cue='04', take=letter, file=base['04']['file'])
    require(not check(base, {'04': '0'*64}, rows, []), 'Blank template failed')
    fresh = {'04': 'a'*64}
    def reject(candidate):
        try:
            check(base, fresh, candidate, sheet)
        except (ValueError, ArithmeticError):
            return
        raise ValueError('Invalid test case was accepted')
    sheet = []
    reject(rows)
    for r in rows:
        r.update(language='en', date='2000-01-01', suno_id=r['take'], styles_sha256='f'*64,
                 listening_notes='test', screen='PASS', duration_s='4', bpm='90', lufs='-23',
                 true_peak_dbtp='-10', quote_corr='0.8', decision='kept' if r['take']=='A' else 'deleted',
                 reason='test', sha256=r['take'].lower()*64)
    sheet = [dict(rows[0], result='PASS')]
    require(check(base, fresh, rows, sheet) == ['04'], 'Valid replacement rejected')
    reject(rows[:2])
    for change in ({'sha256': 'b'*64}, {'decision': 'deleted'}, {'take': 'B'}, {'screen': 'FAIL'},
                   {'styles_sha256': '1'*64}, {'suno_id': 'B'}, {'bpm': '89'}, {'duration_s': '4.1'},
                   {'lufs': '-20'}, {'true_peak_dbtp': '-5'}, {'quote_corr': '0.60'}, {'reason': ''}):
        reject([dict(rows[0], **change), *rows[1:]])
    reject([rows[0], dict(rows[1], decision='kept'), rows[2]])
    sheet[0]['result'] = 'FAIL'
    reject(rows)
    print('INV-116 self-test passed for the template, replacement and rejection cases.')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true')
    if parser.parse_args().self_test:
        self_test()
        return
    base = snapshot()
    delivered = {k: sha256((SOUND/v['file']).read_bytes()).hexdigest() for k, v in base.items()}
    rows = read_csv(OST/'takes.csv')
    replaced = any(delivered[k] != v['sha256'] for k, v in base.items())
    changed = check(base, delivered, rows, read_csv(OST/'acceptance.csv') if replaced else [])
    print(f"INV-116 PASS | {len(base)} cues | {len(rows)} slots | "
          f"{sum(bool(r['suno_id'].strip()) for r in rows)} generated | "
          f"{len(changed)} kept | {sum(r['decision'].strip() == 'deleted' for r in rows)} deleted | "
          f"{len(changed)} music replacements")


# D91 historical entry
if __name__ == '__main__' and (ROOT / 'ci/unlock_scope.py').is_file():
    sys.path.insert(0, str(ROOT / 'ci'))
    from unlock_scope import run
    run('tools/ost/' + Path(__file__).name, sys.argv[1:])
    sys.exit(0)
# D91 end entry
if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, ArithmeticError, csv.Error, KeyError) as error:
        sys.exit(f'INV-116 FAIL | {error}')
