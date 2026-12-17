"""Replay the two forms of xcodebuild success with real isolated and full runs."""
from pathlib import Path
import csv
import sys
import clarity_store as store

root=Path(__file__).resolve().parents[1]/'docs/evidence/build8/storekit'
source=sys.argv[1] if len(sys.argv)>1 else 'c5'
with (root/(source+'-26.2.csv')).open() as f:
    original=list(csv.DictReader(f))
assert len(original)==10
for item in original:
    text=(root/(source+'-raw')/item['log']).read_text()
    case=item['selection']
    observed=store.observe(text,case,item['runtime'],int(item['exit']))
    print(item['log'],observed['result'],observed['passes'],'cases',observed['settlements'],'settled',observed['reason'] or 'verified')
    assert observed['result']=='PASS'
    assert str(observed['passes'])==item['passes']
    assert store.observe(text,case,'26.2',65)['result']=='FAIL'
    assert store.observe(text.replace('SUCCEEDED','FAILED'),case,'26.2',0)['result']=='FAIL'
    assert store.observe(text.replace('passed (','failed (',1),case,'26.2',0)['result']=='FAIL'
    assert store.observe(text+'\nSKInternalErrorDomain Code=3',case,'26.2',0)['result']=='FAIL'
    assert store.observe(text,case,'26.5',0)['result']=='FAIL'
print('Accepted cold-start and all nine verified iOS 26.2 runs. Rejected false success, failed case, nonzero exit, Code 3 and wrong runtime.')
