"""One command for the simulator workbench or portable parity checks."""
from pathlib import Path
from hashlib import sha256
import argparse
import csv
import os
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
EV = ROOT / 'docs/evidence/build8'
MAC = sys.platform == 'darwin'
OUT = ROOT / '.ios-build/clarity-check'
STATUS = {}

def inventory():
    files=sorted(f for f in EV.rglob('*') if f.is_file() and f!=EV/'SHA256SUMS'
                 and f.name!='.DS_Store' and '__pycache__' not in f.parts)
    return ''.join(sha256(f.read_bytes()).hexdigest()+'  '+str(f.relative_to(EV))+'\n' for f in files)

def device():
    with (EV/'device-pass.csv').open() as f: rows=list(csv.DictReader(f))
    if [int(r['step']) for r in rows]!=list(range(1,11)):sys.exit('Device worksheet incomplete')
    for row in rows:
        if not all(row[key].strip() for key in ('tester','device','ios_version','date','build')) or row['build']!='8' or row['result'].lower()!='pass':
            sys.exit('CG-4 pending · record the Release device pass at step '+row['step'])
    import clarity_device
    clarity_device.check(EV/'purchase-pass.csv')
    trace=(EV/rows[7]['trace']).resolve()
    if not trace.is_file() or EV.resolve() not in trace.parents:sys.exit('CG-4 missing device trace')
    print('CG-4 ten recorded results, device trace present. Review the trace against INV-85 separately.')

def run(key, args, env=None):
    log=OUT/(key+'.log')
    print('Running',' '.join(args),flush=True)
    try:
        with log.open('w') as f:
            p=subprocess.run(args,cwd=ROOT,stdout=f,stderr=subprocess.STDOUT,
                             env=dict(os.environ,**(env or {})))
        raw=log.read_text(errors='replace')
        lines=raw.splitlines()
        if p.returncode:print('\n'.join(l[:380] for l in lines[-18:]))
        else:
            for line in lines:
                if len(line)<300 and re.search(r'^(?:CL-|INV-|UG-|\s*Executed [1-9]\d+ tests|gold_pct|silver_or_better|novice_gold|\d+ stops,)',line):
                    print(line)
        return p.returncode==0,raw
    except OSError as error:
        print(error)
        return False,''

def main():
    OUT.mkdir(parents=True,exist_ok=True)
    flags=[]
    def check(key,cmd,env=None):
        ok,data=run(key,cmd,env)
        if not ok:flags.append(key)
        return ok,data
    def result(n,ok):
        STATUS[n]='SKIPPED' if ok is None else ('PASS' if ok else 'FAIL')
    py=[sys.executable,'-B']
    check('boundaries',['bash','lint/check-boundaries.sh'])
    check('format',['make','format-check'])
    lint,_=check('lints',py+['ci/clarity_lint.py'])
    check('unlock',['make','unlock-lint'])
    for source in ('c5', 'c6'):
        check('store-report-'+source,py+['ci/test_clarity_store.py',source])
    check('viewport-crop',py+['tests/regressions/ViewportCrop.py'])
    check('project',py+['tools/make_project.py','--check'])
    raw=OUT/'holdout.csv'
    if raw.exists():raw.unlink()
    prop,output=check('properties',['swift','test','-c','release','--filter','INV1(4[6-9]|5[0-7])|INV68Concert'],
                      dict(HOLDOUT_OUTPUT=str(raw)))
    for key in [146,147,148,149,150,151,152,154,155,156,157]:
        result(key,prop and bool(re.search(r'Test Case .*testINV'+str(key)+r'.* passed',output)))
    if 'testINV68ConcertSearchIsDeferred' not in output:flags.append('missing idle probe')
    hold,_=check('held-out',py+['tools/lanterns_holdout.py','--compare',str(raw)])
    if not hold:result(157,False)
    a,_=check('audio',py+['ci/clarity_audio.py'])
    result(110,a)
    if MAC and os.environ.get('SEAT_RELEASE_PORTABLE') != '1':
        shot,_=check('capture',['bash','ci/clarity-shots.sh','after'])
        frames,_=check('frames',py+['ci/frames.py','--clarity','.ios-build/clarity-after'])
        for n in (150,152,153,159):
            result(n,shot and frames and STATUS.get(n,'PASS')=='PASS')
        concert,_=check('concert',['bash','ci/performance.sh'])
        stress,_=check('stress',['bash','ci/stress.sh'])
        result(68,concert and stress)
        store=[]
        for version in ['26.2','newest','26.5']:
            xcode=os.environ.get('CLARITY_XCODE_'+version.replace('.','_'))
            env={'DEVELOPER_DIR':xcode} if xcode else {}
            ok,_=check('store-'+version,py+['ci/release_store.py',version],env)
            store.append(ok)
        result(158,all(store))
    else:
        for n in (68,150,152,153,158,159):result(n,None)
        print('SKIPPED Mac-only live hit, list, viewport, concert, stress, speech and StoreKit checks.')
    result(85,None)
    if not lint:flags.append('CL static gates')
    expected=EV/'SHA256SUMS'
    if not expected.is_file() or expected.read_text()!=inventory():flags.append('Build 8 evidence inventory')
    else:print('Build 8 evidence SHA256SUMS verified.')
    for key in sorted(STATUS):print(f'INV-{key} {STATUS[key]}')
    if flags or 'FAIL' in STATUS.values():
        print('Failed steps:',', '.join(flags))
        return 1
    print('Completed applicable checks. Device approval is separate.')
    return 0

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    group=parser.add_mutually_exclusive_group()
    group.add_argument('--device',action='store_true')
    group.add_argument('--record',action='store_true')
    group.add_argument('--evidence',action='store_true')
    opts=parser.parse_args()
    if opts.device:device()
    elif opts.record:(EV/'SHA256SUMS').write_text(inventory())
    elif opts.evidence:
        if inventory()!=(EV/'SHA256SUMS').read_text():sys.exit('Build 8 evidence mismatch')
        print('Build 8 evidence verified.')
    else:sys.exit(main())
