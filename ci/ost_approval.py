"""D91–D94. Verify both banks and switch only the approved 23 Drive paths."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

import build10_scope as scope

ROOT = scope.ROOT
SOUND = 'app/Assets/Sound/'
BANK = ROOT / 'assets/ost-v2'
ORIGINAL = scope.INSTALL / 'manifest-v1.json'


def require(ok, error):
    if not ok:
        raise ValueError(error)


def inventory(version):
    baseline = {p: d for p, d in scope.baseline().items() if p.startswith(SOUND)}
    require(len(baseline) == 72, 'Expected 72 Build 9 sound files')
    if version == 'v2':
        baseline.update(scope.approval()['reviewed_sha256'])
    return baseline


def verify_inventory(root=ROOT, version='v2'):
    expected = inventory(version)
    for folder in ('app', 'app/Assets', SOUND):
        require(not (root/folder).is_symlink(), 'Linked bundle folder ' + folder)
    actual = {}
    for path in (root/SOUND).rglob('*'):
        require(not path.is_symlink(), 'Linked sound file or folder ' + str(path))
        if path.is_file():
            actual[path.relative_to(root).as_posix()] = scope.digest(path)
    changed = [n for n in sorted(actual.keys() | expected.keys()) if actual.get(n) != expected.get(n)]
    require(not changed, 'Unapproved sound inventory ' + ', '.join(changed))
    return expected


def manifest(version):
    original = inventory('v1')
    expected = inventory(version)
    require(scope.digest(ORIGINAL) == original[scope.MANIFEST], 'Changed v1 manifest')
    entries = json.loads(ORIGINAL.read_bytes())
    for name in scope.MUSIC:
        path = BANK / version / Path(name).name
        require(scope.digest(path) == expected[name], 'Unapproved source ' + str(path))
        entries[path.name] = expected[name]
    data = (json.dumps(entries, sort_keys=True, indent=2) + '\n').encode()
    require(sha256(data).hexdigest() == expected[scope.MANIFEST], 'Invalid ' + version + ' manifest')
    return data


def identity(root=ROOT):
    expected = verify_inventory(root)
    data = manifest('v2')
    require((root/scope.MANIFEST).read_bytes() == data, 'Manifest bytes differ from approval')
    entries = {Path(n).name: v for n, v in expected.items()
               if n.startswith(scope.DRIVE) and n != scope.MANIFEST}
    require(len(entries) == 39 and json.loads(data) == entries, 'Manifest disagrees with Drive')


def check_probe(root=ROOT):
    # Every approved hash is bound to the same ffprobe result in the pinned
    # installation record. A runner with ffprobe also measures the live streams.
    if not shutil.which('ffprobe'):
        print('SKIPPED fresh ffprobe. Pinned stream and tag checks use exact file hashes.')
        return
    approved = scope.approval()['ffprobe_all_22']
    for name in sorted(scope.MUSIC):
        raw = subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries',
            'stream=codec_name,sample_rate,channels,channel_layout:stream_tags:format_tags',
            '-of', 'json', str(root/name)])
        measured = json.loads(raw)
        require(all(measured[k] == v for k, v in approved.items()), 'Unexpected codec or metadata ' + name)
    print('PASS ffprobe 22/22 AAC stereo 32 kHz, encoder only')


def bundle_hygiene(root=ROOT):
    profile = scope.approval()['ffprobe_all_22']
    stream, = profile['streams']
    require((stream['codec_name'], stream['sample_rate'], stream['channels'], stream['channel_layout'])
            == ('aac', '32000', 2, 'stereo'), 'Invalid approved format')
    expected = inventory('v2')
    sound = set(expected.values())
    require(len(sound) == 72, 'Duplicate approved sound content')
    # Detect extra formats, disguised duplicates and replacement WAVs even outside Drive.
    for path in (root/'app').rglob('*'):
        require(not path.is_symlink(), 'Unexpected bundle link ' + str(path))
        if not path.is_file():
            continue
        name = path.relative_to(root).as_posix()
        if name in expected:
            require(scope.digest(path) == expected[name], 'Unapproved audio encoding ' + name)
        else:
            require(path.suffix.lower() not in {'.flac', '.mp3', '.wav', '.aiff', '.aif',
                    '.m4a', '.aac', '.calls', '.caf', '.ogg'} and scope.digest(path) not in sound,
                    'Extra bundled audio ' + name)
    require(all((root/name).is_file() for name in scope.MUSIC), 'Missing approved music')


def metadata_hygiene(root=ROOT):
    record = scope.approval()
    profile = record['ffprobe_all_22']
    require(set(profile['format']['tags']) == {'major_brand', 'minor_version', 'compatible_brands', 'encoder'}
            and set(profile['streams'][0]['tags']) == {'language', 'handler_name', 'vendor_id'},
            'Non-encoder user metadata')
    for name in scope.MUSIC:
        require(scope.digest(root/name) == record['reviewed_sha256'][name], 'Unreviewed metadata ' + name)
    for path in (root/'app').rglob('*'):
        require(not re.search(r'audition|suno|(?:^|[._ -])(?:tmp|temp|bak|draft)(?:$|[._ -])|~$',
                              path.name, re.I), 'Temporary or audition file ' + str(path))


def change_bank(root, version):
    # Never replace an unknown mix of files. Verify every byte before writing.
    verify_inventory(root, 'v1' if version == 'v2' else 'v2')
    data = manifest(version)
    with tempfile.TemporaryDirectory(dir=root) as scratch:
        staged = Path(scratch)
        for name in scope.MUSIC:
            filename = Path(name).name
            shutil.copyfile(BANK/version/filename, staged/filename)
        (staged/'manifest.json').write_bytes(data)
        expected = inventory(version)
        for name in scope.MUSIC | {scope.MANIFEST}:
            require(scope.digest(staged/Path(name).name) == expected[name], 'Staging failed ' + name)
        for name in [*sorted(scope.MUSIC), scope.MANIFEST]:
            (staged/Path(name).name).replace(root/name)
    verify_inventory(root, version)


def rollback():
    identity()
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        shutil.copytree(ROOT/SOUND, root/SOUND)
        change_bank(root, 'v1')
        require((root/scope.MANIFEST).read_bytes() == ORIGINAL.read_bytes(), 'Rollback manifest mismatch')
        change_bank(root, 'v2')
        identity(root)
    print('INV-194 PASS trial restore of 22/22 v1 files and original manifest, then exact v2 reinstall')


def mutants():
    identity()
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        shutil.copytree(ROOT/SOUND, root/SOUND)

        def reject(label, gate, check, target, replacement):
            check(root)
            saved = target.read_bytes() if target.exists() else None
            if replacement:
                shutil.copyfile(replacement, target)
            else:
                target.unlink()
            try:
                check(root)
            except ValueError as error:
                require(target.name in str(error), label + ' failed for the wrong reason: ' + str(error))
                print(f'PASS {gate} rejected {label} ({target.name})')
            else:
                raise ValueError(gate + ' accepted ' + label)
            if saved is None:
                target.unlink()
            else:
                target.write_bytes(saved)
            check(root)

        opening = root / scope.DRIVE / 'opening.m4a'
        reject('one v1 leftover', 'INV-189', identity, opening, BANK/'v1/opening.m4a')
        reject('FLAC master', 'RL-18', bundle_hygiene, root/SOUND/'opening.flac',
               BANK/'v2/masters/opening.flac')
        reject('unreferenced music', 'RL-17', verify_inventory, root/SOUND/'stray.m4a', opening)
        reject('missing music', 'RL-17', verify_inventory, opening, None)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('mode', choices=('assets', 'rollback', 'mutants', 'install', 'restore'),
                        help='rollback tests a copy. install and restore modify the working tree.')
    mode = parser.parse_args().mode
    if mode == 'assets':
        identity()
        check_probe()
        print('INV-189 PASS 22/22 v2 files, 39 manifest entries, 49 other sound files unchanged')
    elif mode == 'rollback':
        rollback()
    elif mode == 'mutants':
        mutants()
    else:
        change_bank(ROOT, 'v2' if mode == 'install' else 'v1')
        print('PASS', mode, '22 files and Drive manifest')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit('FAIL ' + str(error))
