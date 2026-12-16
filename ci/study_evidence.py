"""G8. Check measured study receipts. A missing device decision blocks release."""
import argparse
import hashlib
import json
import csv
import re
from pathlib import Path
import sys

prefix=Path(__file__).resolve().parents[1]/'docs/evidence/v0.6'

def object_id(kind, body):
    payload = f"{kind} {len(body)}\0".encode() + body
    return hashlib.sha1(payload).hexdigest()


def tree_id(entries):
    # Git sorts directories as if their names ended with a slash.
    def order(row):
        return row[2] + ('/' if row[0] == '40000' else '')

    body = b''.join(f"{mode} {name}\0".encode() + bytes.fromhex(sha)
                    for mode, sha, name in sorted(entries, key=order))
    return object_id("tree", body)


def commit_id(tree, parent, stamp, message):
    author = f"Seat Swarm CI <ci@localhost> {stamp} +0000"
    raw = (f"tree {tree}\nparent {parent}\nauthor {author}\ncommitter {author}\n\n"
           f"{message}\n")
    return object_id("commit", raw.encode())


def validate_revision(data, key, variant, base, branch, removal):
    baseline = tree_id(data['tree'])
    if base != "9287b9bd577d4797957c5fd73e444d84d63c60ee" or baseline != "fb283417e57c650da4abce26446cf04b28e154f8":
        raise ValueError("Unexpected comparison base")
    flag = f"SWIFT_ACTIVE_COMPILATION_CONDITIONS = $(inherited) SW_{key}_{variant}\n"
    addition = ["100644", object_id("blob", flag.encode()), "Study.xcconfig"]
    tree = tree_id(data['tree'] + [addition])
    opened, closed = data["times"][f"{key}-{variant}"]
    message = f"Build S-{key} variant {variant}"
    reverse = f'Revert "{message}"\n\nThis reverts commit {branch}.'
    if (closed < opened or commit_id(tree, base, opened, message) != branch
            or commit_id(baseline, branch, closed, reverse) != removal):
        raise ValueError(f"Unverifiable candidate or revert in S-{key} {variant}")


def check(directory,keys):
    objects=json.loads((directory/'native-objects.json').read_text())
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
            if key in 'FGHIJK':
                validate_revision(objects, key, variant, base, branch, removal)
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
