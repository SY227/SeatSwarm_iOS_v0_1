"""Run the foundation once, prove the upgrade, preserve all output even on failure."""
from pathlib import Path
import argparse
import os
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT)
PY = [sys.executable, '-B']
OUT = ROOT/'.ios-build/upgrade'


def run(name, command, echo=False):
    path = ROOT/'release-check.log' if name=='release' else OUT/(name+'.log')
    print('Running', ' '.join(command), flush=True)
    with path.open('w') as out:
        try:
            with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  text=True, errors='replace') as proc:
                for line in proc.stdout:
                    out.write(line)
                    if echo or line.startswith(('RushProof ', 'INV-', 'PACING ', 'FEEL ')):
                        print(line.rstrip(), flush=True)
                rc=proc.wait()
        except OSError as error:
            print(error,file=out)
            rc=2
    data=path.read_text()
    if rc and not echo:
        print('\n'.join(line[:600] for line in data.splitlines()[-24:]))
    print(name, 'FAIL' if rc else 'PASS', flush=True)
    return rc,data


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--source',action='store_true',help='Preflight only. Never counts as gallery acceptance.')
    args=parser.parse_args()
    OUT.mkdir(exist_ok=True,parents=True)
    statuses={}
    print('Build 12 upgrade',os.environ.get('GITHUB_SHA','local tree'),flush=True)
    failed=False
    if not args.source:
        # Run the portable inventory before the Swift tools emit reports and replay seeds.
        if sys.platform != 'darwin':
            ost,_ = run('ost-install', ['make','ost-install-check'], True)
            failed |= bool(ost)
        os.environ['SMOKE_DIR'] = str(OUT/'smoke')
        foundation,log=run('release',['make','release-check'],True)
        if foundation:
            print('BLOCKED release-check must pass')
            return 2
    else:
        print('SKIPPED release-check and final evidence on the source preflight')
    lint,_=run('rules',PY+['ci/release_lint.py'],True)
    unlock,_=run('free',['make','unlock-lint'],True)
    debug,early=run('rush-debug',['swift','test','-c','debug','--filter','RushProofTests'])
    suites=['RushProofTests','PacingTests','MasteryTests','RemixTests','WeeklyTests','CommuterRouteTests',
            'HapticTests','KeepsakeTests','MotionTests']
    release,results=run('modes',['swift','test','-c','release','--filter','|'.join(suites)])
    def passed(suite):
        return bool(re.search(r"Test Case [^\n]*\b"+suite+r"[. ][^\n]* passed",results))
    def verdict(n,ok):
        statuses[n]='PASS' if ok else 'FAIL'
    digest=r'(?m)^RushProof waves=1008 digest=(\d+)$'
    first=re.findall(digest,early)
    last=re.findall(digest,results)
    verdict(179,not (debug or release or lint) and passed(suites[0]) and len(first)==1 and first==last)
    verdict(180,not release and passed('MasteryTests') and '20/20 traces' in results)
    verdict(181,not release and passed('RemixTests') and '48 timed campaign witnesses' in results
            and len(set(re.findall(r'INV-181 Remix (\w+) 20/20 solved 0 soft-locks',results)))==6)
    verdict(182,not (release or unlock) and passed('WeeklyTests'))
    verdict(184,not (lint or unlock or release) and passed('CommuterRouteTests'))
    if not all(passed(s) for s in suites):
        print('FAIL missing suite results', [s for s in suites if not passed(s)])
        failed=True
    if not args.source or (ROOT/'docs/evidence/build10/swarm/pacing/curves.log').exists():
        rc,_=run('pacing',PY+['ci/pacing.py','--compare',str(OUT/'modes.log')],True)
        failed |= bool(rc)
    else:
        print('SKIPPED recorded pacing comparison in initial source preflight')
    verdict(185,not (release or lint) and passed('HapticTests'))
    feel,curve=run('feel',PY+['ci/feel.py'],True)
    study=ROOT/'docs/evidence/build10/swarm/feel/study.log'
    if study.exists() or not args.source:
        recorded=study.read_text().splitlines() if study.exists() else []
        measured=[line for line in curve.splitlines() if line.startswith('FEEL ')]
        if not measured or recorded!=measured:
            print('FAIL missing or changed motion-study results')
            feel=1
    art,_=run('art',PY+['tests/regressions/KeepsakeArt.py'],True)
    loud,_=run('loudness',PY+['ci/clarity_audio.py'],True)
    compile_mix,_=run('compile-mix',['swiftc','-D','AUDIO_MOOD_TESTS','app/Audio/AudioPolicy.swift',
                                     'flow/VoiceAllocator.swift','tests/regressions/AudioMood.swift',
                                     '-o',str(OUT/'mood')])
    mix=1
    if not compile_mix:
        mix,_=run('audio-mix',[str(OUT/'mood')],True)
    failed |= bool(art or mix or loud or feel)
    if args.source:
        statuses[188]='SKIPPED'
    else:
        gallery,_=run('gallery',PY+['ci/upgrade_gallery.py'],True)
        verdict(188,not gallery)
        # Reuse this run's release traces on macOS. Standalone checks collect their own.
        if sys.platform == 'darwin':
            target = ['make', 'ost-install-check']
            logs = re.search(r'^Logs (.+)$', log, re.M)
            if not logs:
                print('BLOCKED missing Release profile directory')
                return 2
            target.append('OST_PROFILES=' + str(Path(logs[1])/'profiles'))
            ost,_ = run('ost-install', target, True)
            failed |= bool(ost)
    if sys.platform=='darwin' and not args.source:
        rc,_=run('viewports',PY+['ci/frames.py','--clarity','.ios-build/clarity-after'])
        verdict(183,not (rc or lint))
        verdict(186,not (rc or lint or release or art or feel) and passed('KeepsakeTests'))
        verdict(187,not (mix or loud or lint) and 'INV-187 PASS' in log)
    else:
        statuses[183]=statuses[186]=statuses[187]='SKIPPED'
        print('SKIPPED simulator layout here. RG-2 checks UIKit and RG-4 checks all six native traces.')
    for n in sorted(statuses):
        print('INV-'+str(n),statuses[n])
    return int(failed or any(s in ('FAIL','BLOCKED') for s in statuses.values()))


if __name__=='__main__':
    sys.exit(main())
