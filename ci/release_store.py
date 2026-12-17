"""D72. Select a matching Xcode and runtime without changing the system selection."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / '.ios-build'
TARGETS = ('26.2', 'newest', '26.5')


def permits(target, xcode, ios):
    if target == '26.2':
        return xcode[:2] == ios[:2] == (26, 2)
    if target == '26.5':
        return xcode[:2] >= (26, 5) and ios[:2] == (26, 5)
    return target == 'newest' and xcode[:2] >= (26, 6) and ios[:2] >= (26, 6)


def number(value):
    release = tuple(int(n) for n in value.split('.'))
    return release if len(release) > 1 else release + (0,)


def read(path, *args):
    return subprocess.check_output(['xcrun', *args], text=True, timeout=90,
                                   env=dict(os.environ, DEVELOPER_DIR=str(path))).strip()


def inventory(target, log):
    paths = set()
    for parent in (Path('/Applications'), Path.home() / 'Applications'):
        paths.update(p.resolve() for p in parent.glob('Xcode*.app/Contents/Developer'))
    if os.getenv('DEVELOPER_DIR'):
        path = Path(os.environ['DEVELOPER_DIR']).resolve()
        paths.add(path / 'Contents/Developer' if path.suffix == '.app' else path)
    candidates = []
    installed = []
    for path in sorted(paths):
        try:
            version = read(path, 'xcodebuild', '-version')
            xcode = number(re.search(r'^Xcode ([\d.]+)', version, re.M).group(1))
            runtimes = json.loads(read(path, 'simctl', 'list', 'runtimes', '--json'))['runtimes']
            ios = [r for r in runtimes if '.SimRuntime.iOS-' in r['identifier']]
            installed.append(dict(developer=str(path), version=version, runtimes=ios))
            print(version.replace('\n',' '), 'runtimes:', [
                (r['version'],r.get('isAvailable',False)) for r in ios], flush=True)
            for runtime in ios:
                release = number(runtime['version'])
                if runtime.get('isAvailable') and permits(target, xcode, release):
                    # Fix the OS first. Prefer its matching Xcode over a newer
                    # toolchain without its own runtime (e.g. a release candidate).
                    # The 26.5 sentinel reproduces the 26.6/26.5 pairing.
                    expected = (26, 6) if target == '26.5' else release[:2]
                    exact = xcode[:2] == expected
                    candidates.append((release,exact,xcode,path,runtime['identifier']))
        except (ValueError, KeyError, OSError, AttributeError, subprocess.SubprocessError) as error:
            installed.append(dict(developer=str(path),error=str(error)))
            print(path, error, flush=True)
    log.write_text(json.dumps(installed, indent=2)+'\n')
    return max(candidates,default=None),installed


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('target',choices=TARGETS)
    parser.add_argument('--hosted',action='store_true')
    args=parser.parse_args()
    if args.hosted and args.target!='26.2':
        parser.error('The single hosted suite runs on iOS 26.2')
    OUT.mkdir(exist_ok=True)
    logs=Path(tempfile.mkdtemp(prefix='store-policy-'+args.target+'-',dir=OUT))
    match,installed=inventory(args.target,logs/'inventory.json')
    # One installation attempt on a hosted runner only. Never retry a test.
    if not match and args.target=='newest' and os.getenv('GITHUB_ACTIONS')=='true':
        eligible=[(number(r['version'].split()[1]),r['developer']) for r in installed
                  if 'version' in r and number(r['version'].split()[1])[:2]>=(26,6)]
        if eligible:
            xcode,path=max(eligible)
            command = ['xcrun','xcodebuild','-downloadPlatform','iOS']
            # Xcode 26.6 defaults to the 26.5 download. Ask for 26.6 explicitly
            # and check the installed runtime again even if the installer exits 0.
            if xcode[:2] == (26, 6):
                command.extend(['-buildVersion','26.6'])
            try:
                subprocess.run(command,
                               env=dict(os.environ,DEVELOPER_DIR=path),check=True,timeout=900)
            except (OSError,subprocess.SubprocessError) as error:
                print('Platform install unavailable:',error)
            match,installed=inventory(args.target,logs/'after-install.json')
    if not match:
        print('INV-166 BLOCKED · no matching Xcode/iOS for',args.target,
              '· runtime inventory',[(r.get('version'),[i['version'] for i in r.get('runtimes',[])])
                                      for r in installed])
        return 2
    ios,_,xcode,path,key=match
    version='.'.join(map(str,ios[:2]))
    details=dict(policy=args.target,xcode='.'.join(map(str,xcode)),developer=str(path),
                 runtime='.'.join(map(str,ios)),identifier=key,commit=os.getenv('GITHUB_SHA'))
    print('INV-166 selected',details,flush=True)
    (logs/'selected.json').write_text(json.dumps(details,indent=2)+'\n')
    env=dict(os.environ,DEVELOPER_DIR=str(path),SEAT_RUNTIME=key,SEAT_IOS=version)
    mode='hosted' if args.hosted else 'isolated'
    return subprocess.call(['bash','ci/unlock-mac.sh',mode],cwd=ROOT,env=env)


if __name__=='__main__':
    sys.exit(main())
