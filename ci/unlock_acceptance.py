"""Generate the build-specific acceptance register from completed, named checks."""
import csv
import os
from pathlib import Path
import subprocess
import sys
ROOT=Path(__file__).resolve().parents[1]
EVIDENCE=ROOT/'docs/evidence/day-one-unlock'
STEPS=[
    ('Entitlement model and 3,072 contexts','testINV133EveryEntryContext'),
    ('Eight free stops','testINV133EveryEntryContext'),
    ('Paid boundary and exceptions','testINV133EveryEntryContext'),
    ('Daily Seat archive','testINV136EverySupportedArchiveDate'),
    ('Free album and earned items','testINV137FreeDailyAlbum'),
    ('Pre-entry gate, never in room','testINV133EveryEntryContext'),
    ('Progress after cancellation, failure and decline','testINV139CancelledFailedAndDeclinedResumePreserveStopNine'),
    ('Build 6 migration','testINV140BuildSixFreeAccessAndPreferencesSurvive'),
    ('Ownership survives empty or failed restore','testINV141OnlyRevocationRemovesOwnership'),
    ('No pressure or notification prompts','UL-2/4 PASS'),
    ('Input and ticket layout','six ticket frames'),
    ('Arcade has no storefront symbols','INV-144 PASS'),
    ('Name, content and audio freeze','D54 / INV-145 PASS')]
def register(text,source,dest):
    for _,key in STEPS:
        if key not in text:raise ValueError('Missing observation for '+key)
    for marker in ('with 0 failures','UG-3 verified','UG-4 passed 4','INV-75 13 Release captures'):
        if marker not in text:raise ValueError('Missing full run marker '+marker)
    with dest.open('w',newline='',encoding='utf8') as f:
        w=csv.writer(f,lineterminator='\n')
        w.writerow(['invariant','build','check','automated','evidence','location','device'])
        for n,(desc,key) in enumerate(STEPS,133):
            w.writerow(['INV-'+str(n),7,desc,'PASS',key,source,'PENDING' if n in (134,135,136,137,139,141,142,143) else ''])
def run():
    logs=ROOT/'.ios-build'
    logs.mkdir(exist_ok=True)
    record=logs/'day-one-local.log'
    commands=[['make','test'],['make','unlock-lint'],['python3','-B','ci/check-package.py'],
              ['python3','-B','ci/evidence.py'],['make','unlock-store'],['make','unlock-builds'],
              ['python3','-B','ci/frames.py','--tickets','.ios-build/unlock-tickets.json',
               *['docs/evidence/v0.6/'+d+'.json' for d in ['iPhone','SE','iPad']]],
              ['python3','-B','ci/scope.py'],['python3','-B','ci/unlock_scope.py','check'],['make','unlock-mutate']]
    with record.open('w') as out:
        for command in commands:
            with subprocess.Popen(command,cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                                  text=True,errors='replace') as child:
                for line in child.stdout:
                    print(line,end='',flush=True)
                    if 'TicketJPG ' not in line:out.write(line)
                if child.wait():sys.exit('Failed '+str(command)+' see '+str(record))
    register(record.read_text(),'.ios-build/day-one-local.log',EVIDENCE/'acceptance.csv')
    print('Build 7 automated register refreshed. Device results remain separate.')
if __name__=='__main__':run()
