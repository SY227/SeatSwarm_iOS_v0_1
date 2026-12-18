"""Replay the two forms of xcodebuild success with real isolated and full runs."""
from pathlib import Path
import csv
import re
import sys
import clarity_store as store

root=Path(__file__).resolve().parents[1]/'docs/evidence/build8/storekit'
source=sys.argv[1] if len(sys.argv)>1 else 'c5'
with (root/(source+'-26.2.csv')).open() as f:
    original=list(csv.DictReader(f))
assert len(original)==10

# INV-171. No Build 8 or Build 9 full log, even with a forged total,
# establishes either of the two new settlement cases.
historical=(root/(source+'-raw')/'iOS-26.2-1-full.log').read_text()
assert store.observe(historical,'full','26.2',0)['result']=='FAIL'
assert store.observe(historical.replace('15 tests','17 tests'),'full','26.2',0)['result']=='FAIL'

for item in original:
    text=(root/(source+'-raw')/item['log']).read_text()
    case=item['selection']
    observed=store.archived_observation(text,case,item['runtime'],int(item['exit']))
    print('Build 8 archive',item['log'],observed['result'],observed['passes'],'cases',observed['settlements'],'settled',observed['reason'] or 'verified')
    assert observed['result']=='PASS'
    assert str(observed['passes'])==item['passes']
    assert store.archived_observation(text,case,'26.2',65)['result']=='FAIL'
    assert store.archived_observation(text.replace('SUCCEEDED','FAILED'),case,'26.2',0)['result']=='FAIL'
    assert store.archived_observation(text.replace('passed (','failed (',1),case,'26.2',0)['result']=='FAIL'
    assert store.archived_observation(text+'\nSKInternalErrorDomain Code=3',case,'26.2',0)['result']=='FAIL'
    assert store.archived_observation(text,case,'26.5',0)['result']=='FAIL'
print('Archived Build 8 fixtures accepted for cold-start and all nine iOS 26.2 runs. Rejected false success, failed case, nonzero exit, Code 3 and wrong runtime.')

# Replay the recorded diagnostics inside a complete XCTest envelope. The archived
# selection omits case starts, summary and footer. None alone proves the sentinel.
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
# Generating fixtures in memory tests transcript parsing, never a purchase.
def success(case):
    label = f"Test Case '-[SeatSwarmStoreTests.PassStoreTests {case}]'"
    return (f"{label} started.\nINV-158 writable catalog verified on iOS 26.2\n"
            "INV-166 storefront active\n"
            "StoreKit settlement checked before teardown. No unfinished journey transactions.\n"
            f"{label} passed (0.010 seconds).\n")

extra = ('testUnfinishedAtLaunchIsSettled', 'testRefreshFinishesVerifiedEntitlement')
assert store.SETTLEMENT_CASES == extra
assert len(store.CASES) == len(set(store.CASES)) == 17
assert len(store.ORIGINAL_CASES) == 15
assert len(store.STORE_CASES) == sum(store.SETTLEMENTS.values()) == 13
# A fixture cannot turn green if a Swift case is missing or in another suite.
targets = Path(__file__).resolve().parents[1]/'SeatSwarmStoreTests'
declared = sorted((path.stem, name) for path in targets.glob('*.swift')
                  for name in re.findall(r'(?m)^\s*func (test\w+)\(', path.read_text()))
assert declared == sorted((store.suite_for(name),name) for name in store.CASES)
def extend_fixture(text):
    text = text.replace('Executed 11 tests', ''.join(map(success, extra))+'Executed 13 tests')
    return text.replace('Executed 15 tests', 'Executed 17 tests')


# The c6 fixture contains two real finish errors despite successful XCTest
# totals. Keep that transcript as a negative control under the stricter gate.
bad = extend_fixture((root/'c6-raw/iOS-26.2-1-full.log').read_text())
rejected = store.observe(bad,'full','26.2',0)
assert rejected['result']=='FAIL' and rejected['finish_errors']==2 and rejected['passes']==17
full = extend_fixture((root/'c5-raw/iOS-26.2-1-full.log').read_text())
sample = store.observe(full,'full','26.2',0)
assert sample['result']=='PASS' and sample['passes']==17 and sample['settlements']==13
assert sample['writable_checks']==13
for case in extra:
    row=success(case)
    isolated=row+'Executed 1 test, with 0 failures (0 unexpected)\n** TEST EXECUTE SUCCEEDED **\n'
    assert store.observe(isolated,case,'26.2',0)['result']=='PASS'
    for invalid in ['', row+row, row.replace('passed (','skipped ('),
                    row.replace('No unfinished journey transactions.', ''),
                    row.replace('INV-158 writable', 'missing'),
                    row.replace('SeatSwarmStoreTests.PassStoreTests', 'SeatSwarmStoreTests.EntryTests'),
                    row.replace(case,'testAlreadyOwned')]:
        assert store.observe(full.replace(row,invalid),'full','26.2',0)['result']=='FAIL'
# Counts alone cannot substitute for settlement in both cases.
marker='No unfinished journey transactions.'
misplaced = full.replace(success(extra[0]),success(extra[0]).replace(marker,''))
misplaced = misplaced.replace(success(extra[1]),success(extra[1]).replace(marker,marker+'\n'+marker))
assert misplaced.count(marker)==13
assert store.observe(misplaced,'full','26.2',0)['result']=='FAIL'
assert store.observe(full.replace('26.2','26.6'),'full','26.6',0)['result']=='PASS'
assert store.observe(full.replace('17 tests','16 tests'),'full','26.2',0)['result']=='FAIL'
assert store.observe(full.replace("verified on iOS 26.2",'',1),'full','26.2',0)['result']=='FAIL'
assert store.observe(full+full,'full','26.2',0)['result']=='FAIL'
ui=''.join(re.findall(r"Test Case '[^\n]*\.(?:EntryTests|TicketLayoutTests) [^\n]+\n",full))
suite=ui+''.join(fixture(case) for case in sorted(store.STORE_CASES))+footer(17,26)
for case in extra:
    assert store.observe(suite.replace(fixture(case),''),'full','26.5',65)['result']=='FAIL'
    assert store.observe(suite.replace(fixture(case),fixture(case).replace('Code=3','Code=4',1)),
                         'full','26.5',65)['result']=='FAIL'
    # A successful case inside a sentinel run must still prove settlement.
    mixed=suite.replace(fixture(case),success(case).replace('26.2','26.5'))
    mixed=mixed.replace(footer(17,26),footer(17,24))
    assert store.observe(mixed,'full','26.5',65)['result']=='FB22237318'
    assert store.observe(mixed.replace(marker,''),'full','26.5',65)['result']=='FAIL'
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
    full+'\nExecuted 17 tests, with 1 failure (1 unexpected)',
    full+'\n[SKTestSession] Error clearing overrides: Error Domain=SKInternalErrorDomain Code=5',
    full+'\nTest Case abc failed.',
    full+'\nUnfinished at teardown 42',
    full+'\nError finishing transaction',
]:
    assert store.observe(mutation,'full','26.2',0)['result']=='FAIL'
assert policy.number('27')==(27,0)
assert policy.number('27.10')>policy.number('27.9')
print('INV-166 and INV-171 parser fixtures passed with 17 cases and 13 settlement observations. No live StoreKit result inferred.')

# Interleaved unified logging on the hosted iOS 26.2 job 154642973125.
import base64
import json
from ticket_frames import decode_frames
expected=json.loads((root/'tickets.json').read_text())
words=[base64.b64encode(json.dumps(row).encode()).decode() for row in expected]
def record(words):
    return "\n".join(f"TicketFrame [{len(word)}:{word}]" for word in words)
def ticket_log(body):
    key="Test Case '-[SeatSwarmStoreTests.TicketLayoutTests testTicketFrames]'"
    return f"{key} started.\n{body}\n{key} passed (0.724 seconds)."
aq="2026-12-17 20:31:26.516082+0000 SeatSwarm[6165:26750] [AQ]        "
aq+="LoudnessManager.mm:1215  IsHardwareSupported: no plist loaded, returning false"
# Job 154642974223 split the test name, configuration error, guard and
# thrown error across lines. Only the interposed AQ record owns the newline.
for part in ['PassStoreTest', 'configuration file: Er', 'local st', 'Code=-2000 "(n']:
    interrupted=sentinel.replace(part,part+aq+'\n',1)
    assert interrupted != sentinel
    assert store.xctest_transcript(interrupted)==sentinel
    assert store.observe(interrupted,name,'26.5',65)['result']=='FB22237318'
    assert store.observe(interrupted.replace('Code=3','Code=5',1),name,'26.5',65)['result']=='FAIL'
    assert store.observe(interrupted+'\nerror: unrelated failure',name,'26.5',65)['result']=='FAIL'
for noise in [aq+' extra', aq.replace('[AQ]','[SKTestSession]'), aq.replace('false','true'),
              aq.replace('1215','1200'), aq.replace('SeatSwarm[','OtherApp['), aq+' error: store failed']:
    interrupted=sentinel.replace('local st','local st'+noise+'\n',1)
    assert store.xctest_transcript(interrupted)==interrupted
    assert store.observe(interrupted,name,'26.5',65)['result']=='FAIL'
assert store.observe(full.replace('StoreTests','StoreTe'+aq+'\nsts'), 'full', '26.2', 0)['result']=='PASS'
assert store.observe(full+'\n'+aq+'\nerror: failure', 'full', '26.2', 0)['result']=='FAIL'
captured=['TicketFrame '+word for word in words]
captured[0]=aq[:-24]+captured[0]+aq[-24:]
captured[1]+=aq
captured[2]=aq[:49]+captured[2]
history=ticket_log('\n'.join(captured))
assert decode_frames(history,legacy=True)==expected
framed=record(words)
assert decode_frames(ticket_log(framed.replace(']',']'+aq)))==expected
for invalid,legacy in [
    (history,False), (history.replace('2026-', 'abcd-'),True),
    (ticket_log(record(words[:-1])),False), (ticket_log(record(words+[words[0]])),False),
    (ticket_log(record(words[:-1]+[words[0]])),False),
    (ticket_log(framed.replace(']', '',1)),False),
    (ticket_log(framed.replace('[','[9',1)),False),
    (ticket_log(record([words[0]+'2026',*words[1:]])),False),
    (ticket_log(framed).replace('passed','failed'),False),
    (ticket_log(framed).replace('TicketFrame ','TicketFrame [bogus]',1),False),
]:
    try:
        decode_frames(invalid,legacy=legacy)
    except ValueError:
        continue
    raise AssertionError('Invalid TicketFrame record accepted')
print('TicketFrame regression passed for interrupted logs, corruption and duplicate/missing rows.')

# Xcode 27.2 can split the fourth free-entry test name in the same way.
aq27=aq.replace("1215  Is", "1673  [static] Is").replace("returning false", "disallowing hardware")
prefix="testTicketDoesNotStartOrOverwriteTheP"
assert prefix in full
split=full.replace(prefix,prefix+aq27+'\n')
assert store.xctest_transcript(split)==full
assert store.observe(split,"full","26.2",0)["result"]=="PASS"
assert store.observe(split.replace("disallowing hardware","missing"),"full","26.2",0)["result"]=="FAIL"
assert store.observe(split+"\nerror: product unavailable","full","26.2",65)["result"]=="FAIL"

# Job 154918394774. A complete audio rate-limit message interrupted the
# test class name. No case is inferred from the aggregate XCTest count.
piece = (root.parent.parent/'build10/7850481/carc.log').read_text()
launch_case = "Test Case '-[SeatSwarmStoreTests.PassStoreTests testUnfinishedAtLaunchIsSettled]'"
event = launch_case + ' passed (1.051 seconds).\n'
assert store.xctest_transcript(piece) == event, 'Lost the launch test in the live 27.2 transcript'
prefix = launch_case + ' passed (0.010 seconds).\n'
assert full.count(prefix) == 1
mixed = full.replace(prefix, piece)
assert store.observe(mixed,'full','26.2',0)['result']=='PASS'
for replacement in ('', piece.replace('passed', 'failed'), piece.replace('passed', 'skipped'),
                    piece.replace('rateLimit=32hz','rateLimit=31hz'),
                    piece.replace('reporterID=0','reporterID=0 error: failed'),
                    piece.replace('SeatSwarm[','AnotherApp['),piece.replace('[carc]', '[StoreKit]'),
                    piece.replace('dropped.', 'dropped. extra'),piece + piece,
                    piece + 'error: real failure\n', piece + 'Unfinished at teardown 1\n'):
    assert store.observe(full.replace(prefix,replacement),'full','26.2',0)['result']=='FAIL'
assert store.observe(mixed,'full','26.2',65)['result']=='FAIL'
print('INV-166 preserved the exact split 27.2 launch result and rejected all twelve invalid transcripts.')
