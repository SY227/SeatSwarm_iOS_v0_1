"""D54 / INV-145. Confirm the exact unlock delta and replay the pinned OST checks.

The two historical checks include a digest of the whole app and Xcode project.
Check the live tree first, then reconstruct those specific historical files in
a temporary directory. The unmodified OST programs and every audio file come
from this checkout. No checksums, scripts or sound assets are patched.
"""
import argparse
import build10_scope
from contextlib import contextmanager
from hashlib import sha256
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SCOPE = ROOT / 'docs/evidence/day-one-unlock/scope'
BASE = 'bfba55879ee3b448a53b760b2d5c4544a0072133'
PARENT_INDEX = '03fe87dbaf7f87c5e4a0b6c71cd4faf2895443089a578e3f9872f45c5ca9b9b0'
APPROVED = SCOPE / 'approved.json'
PRODUCTION = ('app', 'content', 'tuning', 'flow', 'core', 'stageio', 'SeatSwarm.xcodeproj')
FROZEN = ('assets/ost-v2', 'tools/ost', 'tools/audio', 'docs/ost',
          'docs/evidence/ost-v2', 'docs/evidence/ost-v2-integration', 'config')
FILES = {'.github/workflows/ost.yml', '.github/workflows/ost-integration.yml',
         'docs/Verification-OST-v2.md', 'docs/Verification-OST-v2-integration.md',
         'tests/regressions/test_ost.py'}
REVIEW = {
    'app/PassStore.swift', 'app/RideController.swift', 'app/Render/Story/RideCards.swift',
    'app/Render/Story/StoryControls.swift', 'app/Render/Story/JourneyTicket.swift',
    'stageio/DailySeat.swift', 'SeatSwarm.xcodeproj/project.pbxproj',
    'SeatSwarm.xcodeproj/xcshareddata/xcschemes/LocalStore.xcscheme',
    'SeatSwarm.xcodeproj/xcshareddata/xcschemes/SeatSwarm.xcscheme',
    'SeatSwarm.xcodeproj/xcshareddata/xcschemes/SeatSwarmStoreTests.xcscheme',
}
IGNORE = {'xcuserdata', 'project.xcworkspace', '.DS_Store', '__pycache__'}


def require(ok, reason):
    if not ok:
        raise ValueError('INV-145 ' + reason)


def digest(path):
    require(path.is_file() and not path.is_symlink(), f'missing or linked {path}')
    return sha256(path.read_bytes()).hexdigest()


def before(name):
    return SCOPE / (Path(name).name + '.before')


def original():
    index = SCOPE / 'bfba558.sha256'
    require(digest(index) == PARENT_INDEX, 'parent checksum record changed')
    prefixes = tuple(path + '/' for path in PRODUCTION + FROZEN)
    result = {}
    for line in index.read_text(encoding='utf-8').splitlines():
        value, name = line.split('  ', 1)
        if name.startswith(prefixes) or name in FILES:
            result[name] = value
    return result


def current():
    names = set(FILES)
    for directory in PRODUCTION + FROZEN:
        folder = ROOT / directory
        require(folder.is_dir() and not folder.is_symlink(), f'missing or linked {directory}')
        for p in folder.rglob('*'):
            rel = p.relative_to(ROOT)
            if IGNORE.intersection(rel.parts) or p.suffix == '.xcuserstate':
                continue
            require(not p.is_symlink(), f'link {rel}')
            if p.is_file():
                names.add(rel.as_posix())
    return {name: digest(ROOT / name) for name in sorted(names)}


EIGHT = ROOT / 'docs/evidence/build8'
SEVEN = '7437b72764518baef2b192d21018856e32b6679b'

def build8_changes(live):
    index=EIGHT / 'build7.sha256'
    require(digest(index)=='55ab90948b9adda8091290ce465b42643098f3360423bdb57cdead202876c956', 'Build 7 parent')
    prior={n:v for v,n in [s.split('  ',1) for s in index.read_text().splitlines()]}
    approved=json.loads((EIGHT / 'approved.json').read_text())
    delta={n:v for n,v in live.items() if prior.get(n)!=v}
    require(approved=={'parent':SEVEN,'reviewed_sha256':delta},'unreviewed change since Build 7')
    for n in delta:
        require((n.endswith('.swift') and n.startswith(('core/','app/','flow/','stageio/')) and n!='app/PassStore.swift') or
                n=='SeatSwarm.xcodeproj/project.pbxproj' or n.startswith('content/stages/'), 'excluded change '+n)
        if n in prior:
            require(digest(EIGHT/'frozen'/n)==prior[n], 'incorrect prior source '+n)
        if n.startswith('content/stages/'):
            old,new=[json.loads(x.read_text()) for x in [EIGHT/'frozen'/n,ROOT/n]]
            old['lanterns']['bar']=new['lanterns']['bar']
            require(old==new, 'non-bar change '+n)
    for n in delta:
        if n in prior:live[n]=prior[n]
        else:del live[n]
    print('D67 Build 8 approved input changes',len(delta), flush=True)

NINE = ROOT / 'docs/evidence/release'


def build9_changes(live):
    index = NINE / 'build8.sha256'
    require(digest(index) == '684d82010539bc8deb91497e05f335f6a77752d44b1c2c78a131fe13b2c775df',
            'Build 8 checksum record')
    prior = {name: value for value, name in (line.split('  ', 1) for line in index.read_text().splitlines())}
    approved = json.loads((NINE / 'approved.json').read_text())
    delta = {n: v for n, v in live.items() if prior.get(n) != v}
    require(approved == {'parent': 'faec1027a76bdae427eb87f06ae76ee13f6efc4f',
                         'reviewed_sha256': delta}, 'unreviewed change since Build 8')
    for name in delta:
        require((name.endswith('.swift') and name.startswith(('app/', 'core/', 'flow/', 'stageio/'))
                 and name != 'app/PassStore.swift') or name in {
                     'SeatSwarm.xcodeproj/project.pbxproj', 'content/stages/cafe/09.json'}, 'scope ' + name)
        if name in prior:
            if name.startswith('content/'):
                row = json.loads((ROOT / name).read_bytes())
                require(row['lanterns']['bar'].pop('gate') == {'event': {'tick': 1200}}, 'gate mismatch')
                original_bytes = (json.dumps(row, ensure_ascii=False, indent=2) + '\n').encode()
                require(sha256(original_bytes).hexdigest() == prior[name], 'unexpected changes in cafe')
            live[name] = prior[name]
        else:
            del live[name]
    print('D75 verified Build 9 delta', len(delta), flush=True)


def check(record=False):
    parent, live = original(), current()
    reverted = build10_scope.check(live)
    for name, original_hash in reverted.items():
        if original_hash is None:
            del live[name]
        else:
            live[name]=original_hash
    print('D77–90 reviewed Build 10 delta', len(reverted), flush=True)
    build9_changes(live)
    build8_changes(live)
    for name in REVIEW.intersection(parent):
        require(digest(before(name)) == parent[name], f'parent source differs {name}')
    require(not parent.keys() - live.keys(), f'missing paths {sorted(parent.keys() - live.keys())}')
    changes = {k: v for k, v in live.items() if parent.get(k) != v}
    unexpected = sorted(changes.keys() - REVIEW)
    require(not unexpected, f'out-of-scope changes {unexpected}')
    expected = {'parent': BASE, 'reviewed_sha256': changes}
    if record:
        APPROVED.write_text(json.dumps(expected, sort_keys=True, indent=2) + '\n', encoding='utf-8')
    saved = json.loads(APPROVED.read_text(encoding='utf-8'))
    require(saved == expected, 'unlock source or project changed after review')
    audio = [k for k in live if k.startswith('app/Assets/Sound/')]
    print(f'D54 / INV-145 PASS · {len(live) - len(changes)} pinned parent files, '
          f'{len(audio)} installed sound files including manifest. '
          f'{len(changes)} reviewed unlock files.', flush=True)
    return parent, changes


@contextmanager
def projection():
    parent, changes = check()
    with tempfile.TemporaryDirectory(prefix='seat-ost-') as folder:
        old = Path(folder)
        for name, pinned in parent.items():
            source = before(name) if name in changes else ROOT / name
            if digest(source)!=pinned:source=EIGHT/'frozen'/name
            if not source.is_file():source=NINE/'frozen'/name
            if not source.is_file():source=build10_scope.PROOF/'frozen'/name
            target = old / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source, target)
            require(digest(target) == pinned, f'invalid replay file {name}')
        # Story lint uses the current decision log and reading guides.
        for name in ('docs/decisions.md', 'docs/lanterns.md', 'README.md'):
            shutil.copyfile(ROOT / name, old / name)
        (old / 'dist').mkdir()
        print('OST parent replay · bfba558 app inventory, live pinned soundtrack and tools.', flush=True)
        yield old


def run(program, args):
    if program not in ('tools/ost/integrate.py', 'tools/ost/lint.py', 'tools/ost/frown.py'):
        raise ValueError('Supported replay targets are integrate.py and lint.py')
    with projection() as old:
        if program.endswith(('/lint.py','/frown.py')):
            # Preserve the caller's PDF argument, including external baseline paths.
            subprocess.run([sys.executable, '-B', str(old / program), *args], cwd=ROOT, check=True)
            return
        cli = argparse.ArgumentParser(prog=program)
        cli.add_argument('mode', nargs='?', default='check',
                         choices=['check', 'build', 'revert', 'lint', 'mutate'])
        cli.add_argument('--policy', default='tools/ost/strategy.py', type=Path)
        cli.add_argument('--out', default='docs/ost/integration/acceptance.csv', type=Path)
        opt = cli.parse_args(args)
        output = old / 'dist' / 'candidate.csv'
        policy = old / opt.policy if opt.policy == Path('tools/ost/strategy.py') else opt.policy.resolve()
        subprocess.run([sys.executable, '-B', program, opt.mode, '--policy', str(policy),
                        '--out', str(output)], cwd=old, check=True)
        if opt.mode in ('check', 'build'):
            accepted = ROOT / 'docs/ost/integration/acceptance.csv'
            require(output.read_bytes() == accepted.read_bytes(), 'recalculated acceptance sheet changed')
            dest = opt.out.resolve()
            if dest != accepted:
                require((ROOT / 'dist').resolve() in dest.parents, 'place check exports in dist/')
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(output, dest)
            if opt.mode == 'build':
                source = old / 'dist/selected/Drive'
                dest = ROOT / 'dist/selected/Drive'
                if dest.exists():
                    shutil.rmtree(dest)
                shutil.copytree(source, dest)


if __name__ == '__main__':
    try:
        if sys.argv[1:] in ([], ['check'], ['--record']):
            check(sys.argv[1:] == ['--record'])
        elif len(sys.argv) > 2 and sys.argv[1] == 'run':
            run(sys.argv[2], sys.argv[3:])
        else:
            sys.exit('Use check, --record, or run tools/ost/{lint,integrate}.py [args]')
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
