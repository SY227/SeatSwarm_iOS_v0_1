#!/usr/bin/env python3
"""INV-74/75. Lint engagement and versioning, then verify the Release gallery.

Record on the capture runner with --record --commit "$GITHUB_SHA" --gallery "$LOGS".
Only copy the named Release JPEGs and manifest.json into docs/Captures.
The source hash is portable to a clean archive without a Git database.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import tempfile

ROOT = Path(__file__).resolve().parents[1]
INPUTS = ('app', 'core', 'stageio', 'flow', 'SeatSwarm.xcodeproj', 'content', 'tuning')
SCREENS = ('bus cafe theater wedding ferry concert opening menu map settings '
           'transition lanternNight quietRideHome rush remix postcard guideStill guideDrag guideLanded arriving viewLandmark wrongSide viewSunlight viewWater happy resetConfirm freshMenu').split()
REQUIRED = {f'Release-{screen}.jpg' for screen in SCREENS}
SKIP = {'.DS_Store', '__pycache__', 'xcuserdata', 'project.xcworkspace'}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def build_hash(root):
    digest = hashlib.sha256()
    for folder in INPUTS:
        files = sorted(path for path in (root/folder).rglob('*')
                       if not SKIP.intersection(path.relative_to(root).parts)
                       and path.suffix != '.xcuserstate' and path.is_file())
        require(files, f'No source files in {folder}')
        for path in files:
            digest.update(path.relative_to(root).as_posix().encode('utf-8') + b'\0')
            digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def version(root):
    project = (root/'SeatSwarm.xcodeproj/project.pbxproj').read_text()
    top = re.search(r'^##\s+(.+)', (root/'CHANGELOG.md').read_text(), re.M)
    entry = top and re.match(r'(\d+\.\d+\.\d+)\s+·\s+Build (\d+)\b', top[1])
    require(entry, 'Missing release heading in CHANGELOG.md')
    for setting, value in zip(('MARKETING_VERSION', 'CURRENT_PROJECT_VERSION'), entry.groups()):
        values = re.findall(r'\b' + setting + r'\s*=\s*"?([\d.]+)"?;', project)
        require(len(values) >= 2 and set(values) == {value},
                f'CHANGELOG.md {top[1]} disagrees with {setting} {values}')
    return entry.groups()


def lint_file(path, text):
    code = re.sub(r'//[^\n]*|/\*.*?\*/', '', text, flags=re.S)
    dark = re.search(r'streak|energy|loot[\s_]*box|timed[\s_]*reward|countdown[\s_]*offer|'
                     r'\blives\b|remainingLives|livesLeft|refillLives', code, re.I)
    require(not dark, f'INV-74 {path} contains a prohibited engagement mechanic {dark and dark[0]}')
    # The current opt-in schema has no notification setting.
    require(not re.search(r'\b(UNUserNotificationCenter|registerForRemoteNotifications|'
                          r'UNNotificationRequest|requestAuthorization)\b', code),
            f'INV-74 {path} requests notifications without an opt-in')
    if '/Gameplay/' in path or '/Input/' in path or path.endswith(('RideScene.swift', 'DailyJournal.swift')):
        require(not re.search(r'\b(StoreKit|PassStore|showPass|purchase|SKPaymentQueue)\b|'
                              r'\bstore\s*\.\s*request', code, re.I),
                f'INV-74 {path} exposes a purchase in play')
    if path == 'app/RideController.swift':
        flat = ' '.join(code.split())
        require('!storeGate' in flat and 'game.running(playing && inRoom)' in flat
                and 'storeGate = true setRunning(active)' in flat
                and 'showPass() return } inRoom = true' in flat,
                'INV-74 the purchase gate must stop input before the room opens')


def lint(root):
    for folder in ('app', 'core', 'flow', 'stageio'):
        for path in (root/folder).rglob('*.swift'):
            lint_file(path.relative_to(root).as_posix(), path.read_text())
    return version(root)


def gallery(root, folder, release, record=None):
    manifest = folder/'manifest.json'
    if folder.resolve() == (root/'docs/Captures').resolve():
        images = {path.relative_to(folder).as_posix() for path in folder.rglob('*')
                  if path.suffix.lower() in ('.jpg', '.jpeg', '.png', '.gif', '.heic', '.webp', '.avif')}
        require(images == REQUIRED, f'Unexpected or missing captures {sorted(images ^ REQUIRED)}')
    stored = {} if record else json.loads(manifest.read_text())
    commit = record or stored.get('commit', '')
    require(re.fullmatch('[0-9a-f]{40}', commit) and int(commit, 16), 'Expected full capture commit SHA')
    build = build_hash(root)
    rows = {}
    for name in sorted(REQUIRED):
        data = (folder/name).read_bytes()
        require(data.startswith(b'\xff\xd8\xff') and data.endswith(b'\xff\xd9'), f'Invalid JPEG {name}')
        rows[name] = {'sha256': hashlib.sha256(data).hexdigest(), 'buildSHA256': build}
    require(len({row['sha256'] for row in rows.values()}) == len(rows), 'Duplicated capture')
    expected = {'version': release[0], 'build': release[1], 'commit': commit, 'captures': rows}
    if record:
        manifest.write_text(json.dumps(expected, indent=2) + '\n')
    else:
        require(expected == stored, 'INV-75 stale capture manifest. Re-run the Release simulator tour.')
    return build


def self_test():
    def rejects(check):
        try:
            check()
        except ValueError:
            return
        raise AssertionError('INV-74/75 accepted a negative control')

    for source in ('import StoreKit', 'foo.purchase()', 'UNUserNotificationCenter.current()',
                   'var streak = 0', 'var timedReward = true', 'let lives = 3', 'var energy = 1'):
        rejects(lambda: lint_file('app/Render/Gameplay/RideScene.swift', source))
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        for folder in INPUTS:
            (base/folder).mkdir()
            (base/folder/'source').write_text('A')
        setting = 'MARKETING_VERSION = "0.5.0"; CURRENT_PROJECT_VERSION = "5";\n'
        (base/'SeatSwarm.xcodeproj/project.pbxproj').write_text(setting * 2)
        changelog = base/'CHANGELOG.md'
        changelog.write_text('## 0.4.0 · Build 4')
        rejects(lambda: version(base))
        changelog.write_text('## 0.5.0 · Build 5')
        release = version(base)
        folder = base/'docs/Captures'
        folder.mkdir(parents=True)
        # Only test hash behavior. These byte fixtures never leave the temp directory.
        for name in REQUIRED:
            (folder/name).write_bytes(b'\xff\xd8\xff' + name.encode() + b'\xff\xd9')
        gallery(base, folder, release, 'a'*40)
        check = lambda: gallery(base, folder, release)
        check()
        for path, data in ((base/'flow/source', b'B'), (folder/'unknown.png', b'x'),
                           (folder/'Release-bus.jpg', b'\xff\xd8\xffedited\xff\xd9')):
            before = path.read_bytes() if path.exists() else None
            path.write_bytes(data)
            rejects(check)
            if before is None:
                path.unlink()
            else:
                path.write_bytes(before)
        check()
    print('INV-74/75 rejected purchase, notification, engagement, version, source and capture mutations.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--record', action='store_true', help='Write a fresh capture manifest')
    mode.add_argument('--lint', action='store_true', help='Only check engagement and release version')
    mode.add_argument('--self-test', action='store_true', help='Run negative controls in isolation')
    parser.add_argument('--commit', help='Full commit used to produce the captures')
    parser.add_argument('--gallery', type=Path, default=ROOT/'docs/Captures')
    args = parser.parse_args()
    if args.record != bool(args.commit):
        parser.error('--record and --commit must be used together')
    try:
        if args.self_test:
            self_test()
        else:
            release = lint(ROOT)
            print(f'INV-74/75 engagement and CHANGELOG checks passed for {release[0]} build {release[1]}.')
            if not args.lint:
                digest = gallery(ROOT, args.gallery, release, args.commit)
                print(f'INV-75 {len(REQUIRED)} Release captures, build SHA-256 {digest}')
    except (OSError, ValueError) as exc:
        raise SystemExit(str(exc))
