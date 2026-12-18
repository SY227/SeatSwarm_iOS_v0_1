"""The commit immediately after the final source may change only release evidence."""
import hashlib
import json
import os
from pathlib import Path
import subprocess

import evidence

ROOT = evidence.ROOT


def check():
    folder=ROOT/'docs/Captures'
    stamp=json.loads((folder/'manifest.json').read_bytes())
    build=evidence.gallery(ROOT,folder,evidence.version(ROOT))
    source=stamp['commit']
    if os.environ.get('GITHUB_EVENT_NAME')=='push' and os.environ.get('GITHUB_REF')=='refs/heads/release-ready':
        def git(*args):
            return subprocess.check_output(['git',*args],cwd=ROOT,text=True).strip()
        if git('rev-parse','HEAD')!=os.environ['GITHUB_SHA'] or git('rev-parse','HEAD^')!=source:
            raise ValueError('Capture must immediately follow its source')
        delta=set(git('diff','--name-only','--no-renames',source,'HEAD').splitlines())
        if not {'SHA256SUMS','docs/Captures/manifest.json'}<=delta or any(
                p!='SHA256SUMS' and not p.startswith(('docs/Captures/','docs/evidence/build10/')) for p in delta):
            raise ValueError('Non-evidence edits during gallery import')
    # Compare production inputs again after building. The complete inventory
    # was checked on the untouched checkout by release-check.
    for line in (ROOT/'SHA256SUMS').read_text().splitlines():
        expected,path=line.split('  ',1)
        if path.startswith(tuple(s+'/' for s in (*evidence.INPUTS,'docs/Captures'))):
            if hashlib.sha256((ROOT/path).read_bytes()).hexdigest()!=expected:
                raise ValueError('Modified release file '+path)
    print('Gallery source',source,'buildSHA256',build)


if __name__=='__main__':
    check()
