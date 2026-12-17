"""Bind a native observation to its production inputs and checkout."""
from pathlib import Path
import json
import os
import sys

from evidence import build_hash


def current():
    identity = build_hash(Path(__file__).resolve().parents[1])
    return {'inputs': identity, 'commit': os.getenv('GITHUB_SHA', '')}


def validate(folder, expected):
    tag = json.loads((folder / 'source.json').read_text())
    if tag.get('inputs') != expected['inputs'] or (expected['commit'] and tag.get('commit') != expected['commit']):
        raise ValueError('Profile collected from another source revision')
    return tag['commit']


if __name__ == '__main__':
    (Path(sys.argv[1]) / 'source.json').write_text(json.dumps(current(), sort_keys=True)+'\n')
