"""Bind Release evidence to its immediate source and verify the Build 17 pin repair."""
import hashlib
import json
import os
from pathlib import Path
import subprocess

import evidence

ROOT = evidence.ROOT


def check_delta(source, delta):
    required = {'SHA256SUMS', 'docs/Captures/manifest.json'}
    if not required <= delta:
        raise ValueError('Missing gallery or checksum inventory')
    extra = {p for p in delta - required
             if not p.startswith(('docs/Captures/', 'docs/evidence/build10/'))}
    if not extra:
        return
    # This capture was generated on the exact text correction. The app and
    # all 27 images are still bound to the parent by evidence.gallery().
    pins = {
        'ci/ost_install.py': 'b78d585e80a1130b1334abbac595042bd8c03aee957ad7a0f6e2e7005406742f',
        'ci/ost_scope.py': '84dab6d616b9ee53594320778165f2f2c6a21226ada741c3f2f30082fc2d66ee',
        'ci/unlock_scope.py': 'ecd336b461237a10a45289fbce9be99b24bfb7eb5038e6767790aa54b5494a6a',
        'docs/evidence/build17/frozen/docs/ost/SeatSwarm_Suno_Prompts.txt':
            '394acfd92a75e10244d528ea81a067f984236590596dc53fd6603224b8df7f8c',
    }
    if (source != '71f6720fb2e06c094c04f139a3af62a2c6f2a45a'
            or extra != set(pins) | {'ci/upgrade_gallery.py'}
            or delta - required - extra - {'docs/Captures/' + name for name in evidence.REQUIRED}):
        raise ValueError('Non-evidence edits during gallery import')
    for name, expected in pins.items():
        if hashlib.sha256((ROOT/name).read_bytes()).hexdigest() != expected:
            raise ValueError('Unreviewed soundtrack pin change ' + name)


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
        check_delta(source, delta)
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
