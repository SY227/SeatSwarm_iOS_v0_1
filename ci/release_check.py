"""Build 10 verification entry point. Child logs are always kept, including failures."""
from pathlib import Path
from hashlib import sha256
import csv
import os
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
EV = ROOT/'docs/evidence/build10'
MAC = sys.platform == 'darwin'
PY = [sys.executable, '-B']
os.chdir(ROOT)


def device_trace(base, row):
    # The worksheet requires both the measured hitch ratio and the recording.
    # Accept an Instruments package, a single trace or its compressed export.
    import zipfile
    trace = (base/row['trace']).resolve()
    if base.resolve() not in trace.parents or not re.search(r'\d', row.get('notes') or ''):
        return False
    if trace.suffix == '.trace':
        if trace.is_dir():
            return any(f.is_file() and trace in f.resolve().parents and f.stat().st_size
                       for f in trace.rglob('*'))
        return trace.is_file() and trace.stat().st_size > 0
    if trace.is_file() and trace.suffix == '.zip' and zipfile.is_zipfile(trace):
        with zipfile.ZipFile(trace) as z:
            return any(info.file_size and re.search(r'\.trace(/|$)',info.filename) for info in z.infolist())
    return False


def device():
    from clarity_device import check
    with (EV/'device-pass.csv').open() as stream:
        rows = list(csv.DictReader(stream))
    if [r['step'] for r in rows] != list(map(str,range(1,9))):
        sys.exit('RG-6 incomplete play worksheet')
    for row in rows:
        if (row['result'].lower()!='pass' or row['build']!='10' or
                not all(row[k].strip() for k in ('tester','device','ios_version','date'))):
            sys.exit('RG-6 pending play worksheet step '+row['step'])
    if not device_trace(EV, rows[4]):
        sys.exit('RG-6 missing Instruments trace or measured hitch ratio')
    check(EV/'purchase-pass.csv', build='10')
    print('Both Build 10 worksheets completed. Simon reviews the trace for INV-85.')


def main():
    build = ROOT/'.ios-build'
    build.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix='release-',dir=build))
    failures = []
    status = {i:'SKIPPED' for i in (*range(160,179),187)}
    print('Logs',out,flush=True)
    if os.getenv('GITHUB_SHA'):
        print('Commit',os.getenv('GITHUB_SHA'))
    elif (ROOT/'.git').exists():
        subprocess.run(['git','rev-parse','HEAD'],check=True)

    def run(key,cmd,env=None):
        path = out/(key+'.log')
        print('Running',' '.join(cmd),flush=True)
        with path.open('w') as f:
            try:
                code=subprocess.call(cmd,env=dict(os.environ,**(env or {})),stdout=f,stderr=subprocess.STDOUT)
            except OSError as exc:
                print(exc,file=f)
                code=127
        data=path.read_text(errors='replace')
        lines=data.splitlines()
        if code:
            failures.append(key)
            print('\n'.join(s[:500] for s in lines[-16:]))
        else:
            for line in lines:
                if re.search(r'^(RL-|CL-|UL-|Stop 9:|INV-17[24] |INV-75 |Audio mailbox|Concert replay|Cue dispatch|Concert 48|\s*Executed [1-9]\d+ tests, with 0 failures|INV-16[78] |Seat Swarm 0.9.0)',line):
                    print(line[:400])
        return code,data

    def result(code):
        return 'PASS' if code == 0 else 'FAIL'

    inventory=0
    for line in Path('SHA256SUMS').read_text().splitlines():
        expected,name=line.split('  ',1)
        p=Path(name)
        if not p.is_file() or p.is_symlink() or sha256(p.read_bytes()).hexdigest()!=expected:
            inventory+=1
            print('Checksum mismatch',p)
    if inventory:
        failures.append('SHA256SUMS')
    else:
        print('Verified repository SHA256SUMS before running tests.')
    lint,_=run('release-lint',PY+['ci/release_lint.py'])
    cl,_=run('clarity-lint',PY+['ci/clarity_lint.py'])
    run('unlock-lint',['make','unlock-lint'])
    run('boundaries',['make','lint'])
    identity,_=run('identity',PY+['ci/release_identity.py'])
    status[170]=status[178]=result(identity or inventory)
    gallery,_=run('gallery',PY+['ci/evidence.py'])
    status[177]=result(gallery)
    status[176]=result(lint)
    fixtures,_=run('frame-fixtures',PY+['tests/regressions/FrameWork.py'])
    status[174]=result(fixtures)
    portable,_=run('settlement-controls',PY+['ci/settlement_mutations.py','--portable'])
    if portable:status[172]='FAIL'
    run('negative-profile-tests',PY+['tests/regressions/ClaritySpans.py','--self-test'])
    run('replay-controls',PY+['ci/test_release_replays.py'])
    run('trace-controls',PY+['ci/test_release_trace.py'])
    run('store-fixtures',PY+['ci/test_clarity_store.py','c6'])
    run('reviewed-holdout',PY+['tools/lanterns_holdout.py'])
    import shutil
    if shutil.which('swift') and shutil.which('swiftc'):
        verify,log=run('verify',['make','verify'])
        if not re.search(r'Executed (?:1(?:7[7-9]|[89]\d)|[2-9]\d\d|\d{4,}) tests, with 0 failures',log):
            failures.append('full XCTest count')
        compile_policy,_=run('compile-audio',['swiftc','-D','AUDIO_POLICY_TESTS','app/Audio/AudioPolicy.swift',
                                              'tests/regressions/INV-163.swift','-o',str(out/'audio-policy')])
        if not compile_policy:
            run('audio-policy',[str(out/'audio-policy')])
        # Use the same native invocations directly below on macOS, preserving every profile.
        clarity,_=run('clarity',['make','clarity-check'],{'SEAT_RELEASE_PORTABLE':'1'})
        prop,tests=run('release-properties',['swift','test','-c','release','--filter','INV1(6[0-9]|70)'])
        for i in (167,168,169):
            passed=re.search(r'Test Case .*testINV'+str(i)+r'.* passed',tests)
            status[i]=result(prop or not passed or (cl if i==169 else 0))
        raw=build/'clarity-check/holdout.csv'
        if raw.is_file():
            check,_=run('holdout',PY+['tools/lanterns_holdout.py','--compare',str(raw)])
            if check: status[167]='FAIL'
        else:
            status[167]='BLOCKED'
    else:
        print('BLOCKED Swift 6.0.3 toolchain unavailable. No XCTest or new simulator evidence.')
        failures.append('swift')
        for i in (167,168,169):status[i]='BLOCKED'
    if MAC:
        unlock,_=run('unlock',['make','unlock-check'])
        mutations,_=run('settlement-mutants',PY+['ci/settlement_mutations.py'])
        status[172]='BLOCKED' if mutations == 2 else result(mutations or portable)
        run('ui',['bash','ci/clarity-shots.sh','after'])
        run('ui-frames',PY+['ci/frames.py','--clarity','.ios-build/clarity-after'])
        g3,_=run('g3',['bash','ci/mac-qa.sh'],{'SEAT_REPLAY_SERIES':'1','SEAT_REPLAY_ONLY':'0',
                                              'SEAT_FRAMES_ONLY':'0'})
        status[165]=result(g3)
        store=[run('store-'+target,PY+['ci/release_store.py',target])[0] for target in ('26.2','newest','26.5')]
        status[166]='BLOCKED' if 2 in store else result(any(store))
        status[171]='BLOCKED' if 2 in store else result(unlock or any(store))
        run('ost-trials',['bash','docs/evidence/ost-v2-install/swarm/live.sh','.ios-build/ost-swarm'])
        profiles=out/'profiles'
        profiles.mkdir()
        for case in ('performance','stress'):
            for i in range(1,4):
                existing=set(build.glob(case+'-*'))
                run(case+str(i),['make',case],{'STRESS_SECONDS':'300'})
                for directory in set(build.glob(case+'-*'))-existing:
                    shutil.copytree(directory,profiles/directory.name)
        _,report=run('worst',PY+['ci/release_metrics.py',str(profiles)])
        print(report)
        for n in (*range(160,165),173,175,187):
            found=re.search(r'INV-'+str(n)+r'\s*\|\s*(PASS|FAIL|BLOCKED)',report)
            status[n]=found.group(1) if found else 'BLOCKED'
    else:
        print('SKIPPED macOS simulator, StoreKit, UIKit and binary checks. RG-2 to RG-4 run on hosted Macs.')
    for n,label in status.items():
        print(f'INV-{n} {label}')
    if failures: print('Failed or unavailable:',', '.join(failures))
    return int(bool(failures) or any(v in ('BLOCKED','FAIL') for v in status.values()))


if __name__=='__main__':
    if sys.argv[1:]==['--device']:
        device()
    elif sys.argv[1:]:
        sys.exit('Use make release-check or --device')
    else:
        sys.exit(main())
