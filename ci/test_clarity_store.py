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

# Replay the recorded diagnostics inside a complete XCTest envelope. The archived
# selection omits case starts, summary and footer. None alone proves the sentinel.
import re
import release_store as policy

def fixture(case):
    recorded=(root/'c2-26.5.log').read_text()
    start=recorded.index('INV-158 writable catalog verified')
    end=recorded.index('INV-158 cold-start',start)
    sample=recorded[start:end].replace('testCancelIsSilent', case)
    # D72 clears transactions only once the storefront is usable.
    sample=re.sub(r'^Error deleting all transactions: .*\n','',sample,flags=re.M)
    return f"Test Case '-[SeatSwarmStoreTests.PassStoreTests {case}]' started.\n"+sample

def footer(n,errors):
    return f'Executed {n} tests, with {errors} failures ({errors//2} unexpected)\n** TEST EXECUTE FAILED **\n'

name='testRefundRelocks'
sentinel=fixture(name)+footer(1,2)
assert store.observe(sentinel,name,'26.5',65)['result']=='FB22237318'
for mutation in [
    sentinel.replace('Code=3','Code=4',1),sentinel.replace('No purchase attempted.', 'purchase started'),
    sentinel.replace('Error saving configuration file','Error purchasing product'),
    sentinel.replace('26.5','26.2'),sentinel.replace('SKInternalErrorDomain', 'Unknown',1),
    sentinel.replace('INV-158','INV-166 storefront active\nINV-158'),
    sentinel.replace('SeatSwarmPrototype','DifferentBundle'),
    sentinel+'\nerror: unrelated build failure',sentinel.replace('2 failures','3 failures'),
    sentinel+'SKInternalErrorDomain Code=3',sentinel+'Error finishing transaction',
    sentinel.replace('TEST EXECUTE FAILED', 'TEST EXECUTE SUCCEEDED'),
    sentinel+fixture(name),sentinel.replace('testRefundRelocks','testOther'),
    sentinel.replace('Error saving configuration file','Error deleting all transactions'),
    sentinel+'\nTest Case blah failed',sentinel.replace('started.', 'skipped.'),
]:
    assert store.observe(mutation,name,'26.5',65)['result']=='FAIL',mutation
for version,exit_code in [('26.2',65),('26.6',65),('26.5',0),('26.5',124)]:
    assert store.observe(sentinel,name,version,exit_code)['result']=='FAIL'
full=(root/(source+'-raw')/'iOS-26.2-1-full.log').read_text()
assert store.observe(full.replace('26.2','26.6'),'full','26.6',0)['result']=='PASS'
assert store.observe(full.replace('15 tests','14 tests'),'full','26.2',0)['result']=='FAIL'
assert store.observe(full.replace("verified on iOS 26.2",'',1),'full','26.2',0)['result']=='FAIL'
assert store.observe(full+full,'full','26.2',0)['result']=='FAIL'
ui=''.join(re.findall(r"Test Case '[^\n]*\.(?:EntryTests|TicketLayoutTests) [^\n]+\n",full))
suite=ui+''.join(fixture(case) for case in store.STORE_CASES)+footer(15,22)
assert store.observe(suite,'full','26.5',65)['result']=='FB22237318'
assert store.observe(suite.replace('passed (','failed (',1),'full','26.5',65)['result']=='FAIL'
assert store.observe(suite.replace('Code=3','Code=7',1),'full','26.5',65)['result']=='FAIL'
assert not store.accepted('26.5',['PASS']*10)
assert not store.accepted('26.2',['FB22237318']*10)
assert not store.accepted('26.5',['FB22237318']*9+['FAIL'])
assert not store.accepted('26.6',['PASS']*9)
assert store.accepted('26.5',['FB22237318']*10)
assert store.accepted('26.6',['PASS']*10)
assert policy.permits('26.2',(26,2),(26,2))
assert policy.permits('26.5',(26,6),(26,5))
assert policy.permits('newest',(27,0),(27,0))
assert policy.permits('newest',(26,6),(26,6,1))
for os_version in [(26,2),(26,3),(26,4),(26,5,1)]:
    assert not policy.permits('newest',(27,0),os_version)
assert not policy.permits('newest',(26,5),(26,6))
assert not policy.permits('26.2',(26,6),(26,2))
assert not policy.permits('26.5',(26,6),(26,4))
# XCTest and unified logging can share a line (observed on c5/c6).
prefixed=sentinel.replace('iOS 26.5\n', 'iOS 26.52026-12-17 18:39:31.399825+0000 SeatSwarm[1:2]\n')
prefixed=prefixed.replace("Test Case '", "SeatSwarm[1:2]Test Case '")
assert store.observe(prefixed,name,'26.5',65)['result']=='FB22237318'
for mutation in [
    full.replace('PassStoreTests','OtherTests'),
    full.replace('No unfinished journey transactions.', '', 1),
    full.replace("]' started.", "]' renamed.", 1),
    full+'\nerror: unexpected XCTest failure',
    full+'\nExecuted 15 tests, with 1 failure (1 unexpected)',
    full+'\n[SKTestSession] Error clearing overrides: Error Domain=SKInternalErrorDomain Code=5',
    full+'\nTest Case abc failed.',
]:
    assert store.observe(mutation,'full','26.2',0)['result']=='FAIL'
assert policy.number('27')==(27,0)
assert policy.number('27.10')>policy.number('27.9')
print('INV-166 policy regressions passed. No live StoreKit result inferred.')
