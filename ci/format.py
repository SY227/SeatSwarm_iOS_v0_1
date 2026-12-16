#!/usr/bin/env python3
"""Use the selected toolchain's swift-format. Check a temporary copy to leave the worktree intact."""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
os.chdir(root)
args = argparse.ArgumentParser(description=__doc__)
args.add_argument('--write', action='store_true')
write = args.parse_args().write
files = [Path('Package.swift')]
for folder in ('core', 'stageio', 'flow', 'app', 'tests', 'swarm', 'tools'):
    files += sorted(p for p in Path(folder).rglob('*.swift') if p != Path('core/Ride.swift'))
formatter = ['swift', 'format', 'format', '--configuration', str(root / '.swift-format'),
             '--parallel', '--in-place']
# Keep relative paths so formatting failure diagnostics identify the real source file.
with tempfile.TemporaryDirectory(prefix='seat-format-') as tmp:
    target = Path(tmp)
    for path in files:
        (target / path).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(path, target / path)
    for _ in range(3):
        before = [(target / path).read_bytes() for path in files]
        subprocess.run([*formatter, *files], cwd=target, check=True)
        if all((target / path).read_bytes() == content for path, content in zip(files, before)):
            break
    else:
        sys.exit('swift-format did not stabilize. Check the toolchain against .swift-version.')
    changed = [path for path in files if path.read_bytes() != (target / path).read_bytes()]
    if write:
        for path in changed:
            shutil.copyfile(target / path, path)
    elif changed:
        for path in changed:
            print(f'{path}: formatting differs')
        # Emit a portable repair patch for contributors on a different Swift version.
        if os.environ.get("GITHUB_ACTIONS") == "true":
            import base64
            import difflib
            import gzip
            for path in changed:
                delta = ''.join(difflib.unified_diff(
                    path.read_text().splitlines(True), (target / path).read_text().splitlines(True),
                    fromfile=f"a/{path}", tofile=f"b/{path}"))
                if delta:
                    print("FormatPatch " + base64.b64encode(gzip.compress(delta.encode())).decode())
        sys.exit('Run make format using the Swift version in .swift-version.')
    print(f'G0 checked {len(files)} Swift files. Updated {len(changed)}.')
