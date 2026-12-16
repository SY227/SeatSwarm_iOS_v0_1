"""G8. Check measured study receipts. A missing device decision blocks release."""
import argparse
import csv
import re
from pathlib import Path
import sys

prefix=Path(__file__).resolve().parents[1]/'docs/evidence/v0.6'
def check(directory,keys):
    seen=set()
    revisions=set()
    for f in sorted(directory.glob('native-*.tsv')):
        for row in csv.reader(f.read_text().splitlines(),delimiter='\t'):
            key,variant,base,branch,removal,result=row
            if not all(re.fullmatch(r'[0-9a-f]{40}',v) for v in [base,branch,removal]):
                raise ValueError(f'Invalid revision in {f}')
            if (key,variant) in seen or len({base,branch,removal})!=3 or branch in revisions or removal in revisions:
                raise ValueError(f'Duplicate evidence in {f}')
            if variant not in ('A','B','C') or key not in 'EFGHIJK':
                raise ValueError(f'Unexpected key or variant in {f}')
            label = {'G':f'S-G {variant} ',
                     'H':'S-H '+('four','six','composer')['ABC'.index(variant)]+' ',
                     'J':'story '+('card','vignette','diorama')['ABC'.index(variant)]+' '}.get(key, f'S-{key}={variant}')
            if not result or result.startswith('FAIL') or label not in result:
                raise ValueError(f'Unmeasured candidate S-{key} {variant}')
            seen.add((key,variant))
            revisions.update([branch,removal])
    required={(s,v) for s in keys for v in 'ABC'}
    if required-seen:
        raise ValueError(f"Missing native branch evidence: {sorted(required-seen)}")
    print(f'G8 verified {len(seen)} native branches with removal SHAs.')
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--playtest',action='store_true')
    args=cli.parse_args()
    try:
        check(prefix,'FGHIJK' if args.playtest else 'EFGHIJK')
    except ValueError as exc:
        sys.exit(str(exc))
