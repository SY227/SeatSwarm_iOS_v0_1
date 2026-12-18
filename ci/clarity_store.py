"""INV-158. Run serial StoreKit checks on exactly the requested simulator runtime.

Each of the nine invocations starts a new XCTest host. Keep every log and xcresult,
including failures; retries never replace an observation.
"""
import argparse
import csv
import json
import os
from pathlib import Path
import re
import subprocess
import sys

from simulator import choose

ROOT = Path(__file__).resolve().parents[1]
TARGET = 'SeatSwarmStoreTests'
ORIGINAL_CASES = (
    'testRefundRelocks', 'testRestoreOwned', 'testRestoreEmpty', 'testCancelIsSilent',
    'testPurchaseFailure', 'testAlreadyOwned', 'testRestoreFailurePreservesOwnership',
    'testPurchaseOpensStopNine', 'testTicketTapStartsThePaidRoom', 'testOfflineKnownAndNew',
    'testPendingThenApproved', 'testTicketDoesNotStartOrOverwriteThePendingRoom',
    'testFreeAlbumAndArchiveHaveNoStoreDependency', 'testAlbumAndFreeSettingsLayout',
    'testTicketFrames',
)
SETTLEMENT_CASES = (
    'testUnfinishedAtLaunchIsSettled', 'testRefreshFinishesVerifiedEntitlement',
)
CASES = ORIGINAL_CASES + SETTLEMENT_CASES
MATRIX = ('testRefundRelocks', 'testRestoreOwned', 'full')
FIELDS = ('runtime', 'iteration', 'selection', 'result', 'exit', 'passes',
          'writable_checks', 'settlements', 'finish_errors', 'code_3', 'log', 'reason')


STORE_CASES = frozenset(ORIGINAL_CASES[:11] + SETTLEMENT_CASES)
CASE = re.compile(r"^Test Case '-\[SeatSwarmStoreTests\.(\w+) (test\w+)\]' (started|passed|failed|skipped)\b")
SIGNATURE = re.compile(
    r'(Error saving configuration file|Error clearing overrides|'
    r'Error setting value to 1 for identifier 2 for ai\.foxforgestudio\.SeatSwarmPrototype|'
    r'Error fetching value for identifier 2 for ai\.foxforgestudio\.SeatSwarmPrototype)'
    r': Error Domain=SKInternalErrorDomain Code=3 "(?:\(null\))"\s*$')
GUARD = 'failed - StoreKit Test could not activate the local storefront. No purchase attempted.'
THROWN = 'failed: caught error: "Error Domain=NSURLErrorDomain Code=-2000 "(null)""'


# Complete observations expected from the host's real settled() calls. A
# settlement printed by a different case cannot attest to this case.
SETTLEMENTS = {
    'testAlreadyOwned': 3, 'testOfflineKnownAndNew': 1, 'testPendingThenApproved': 1,
    'testPurchaseOpensStopNine': 1, 'testRefundRelocks': 2,
    'testRestoreFailurePreservesOwnership': 1, 'testRestoreOwned': 1,
    'testTicketTapStartsThePaidRoom': 1,
    'testUnfinishedAtLaunchIsSettled': 1, 'testRefreshFinishesVerifiedEntitlement': 1,
}


def suite_for(case):
    if case in STORE_CASES:
        return 'PassStoreTests'
    return 'TicketLayoutTests' if case == 'testTicketFrames' else 'EntryTests'


def complete_success(log, required):
    current = None
    seen = set()
    for line in log.splitlines():
        event = CASE.match(line)
        if event:
            suite, case, status = event.groups()
            if case not in required or case in seen or suite != suite_for(case):
                return False
            if status == 'started':
                if current:
                    return False
                current, stamps, settled = case, 0, 0
            elif (current == case and status == 'passed' and stamps == int(case in STORE_CASES)
                  and settled == SETTLEMENTS.get(case, 0)):
                seen.add(case)
                current = None
            else:
                return False
        elif ('Test Case ' in line or 'SKInternalErrorDomain' in line or
              re.search(r'(?:^|: )error:|Executed \d+ tests?, with [1-9]\d* failures?',line)):
            return False
        elif 'INV-158 writable catalog verified' in line:
            if current is None:
                return False
            stamps += 1
        elif 'No unfinished journey transactions.' in line:
            if current is None:
                return False
            settled += 1
    return current is None and seen == required


def known_setup(log, required, rc):
    """Pair individual failed tests with the precise guard, before the store is used."""
    if 'Unfinished at teardown' in log:
        return False
    if rc != 65 or not re.search(r'(?m)^\*\* TEST (?:EXECUTE )?FAILED \*\*\s*$', log):
        return False
    if re.search(r'Error finishing transaction|TEST (?:EXECUTE )?SUCCEEDED|'
                 r'QA timed out|unexpected exit|crashed|fatal error:', log, re.I):
        return False
    seen, failed = set(), set()
    current = None
    for line in log.splitlines():
        match = CASE.match(line)
        if match:
            suite, case, event = match.groups()
            if case not in required or case in seen or suite != suite_for(case):
                return False
            if event == 'started':
                if current:
                    return False
                current, setup, errors, active, stamp, settled = case, set(), [], False, 0, 0
                continue
            if current != case or event == 'skipped' or stamp != int(case in STORE_CASES):
                return False
            if event == 'failed':
                if (case not in STORE_CASES or active or errors != [GUARD, THROWN] or
                        not setup.intersection({'Error saving configuration file', 'Error clearing overrides'})):
                    return False
                failed.add(case)
            elif errors or setup or settled != SETTLEMENTS.get(case, 0):
                return False
            seen.add(case)
            current = None
        elif line.startswith('Test Case '):
            return False
        elif 'INV-158 writable catalog verified' in line:
            if not current or not re.search(r'verified on iOS 26\.5(?!\d)',line):
                return False
            stamp += 1
        elif 'INV-166 storefront active' in line or 'No unfinished journey transactions.' in line:
            if not current:
                return False
            active = True
            settled += line.count('No unfinished journey transactions.')
        elif 'SKInternalErrorDomain' in line or re.search(r'Error (saving|clearing|setting|fetching|deleting) .+: Error Domain=',line):
            sig = SIGNATURE.search(line)
            if (not current or not sig or not stamp or active or errors or
                    line.count('SKInternalErrorDomain') != 1 or sig[1] in setup):
                return False
            setup.add(sig[1])
        elif 'error:' in line.lower():
            marker = f'error: -[SeatSwarmStoreTests.PassStoreTests {current}] : '
            if not current or marker not in line or 'PassStoreTests.swift:' not in line:
                return False
            errors.append(line.split(marker,1)[1].strip())
    counts = re.findall(r'Executed (\d+) tests?, with (\d+) failures?', log)
    return bool(failed and seen == required and not current and counts and
                tuple(map(int, counts[-1])) == (len(required), 2 * len(failed)))


def accepted(version, results):
    if len(results) != 10:
        return False
    if version == '26.5':
        return 'FB22237318' in results and set(results) <= {'PASS', 'FB22237318'}
    return (version == '26.2' or tuple(map(int,version.split('.'))) >= (26,6)) and set(results) == {'PASS'}


def destination(inventory, version):
    key = os.getenv('SEAT_RUNTIME','com.apple.CoreSimulator.SimRuntime.iOS-' + version.replace('.', '-'))
    rows = inventory['devices'].get(key, [])
    selected = {'devices': {key: rows}}
    if 'runtimes' in inventory:
        matches = [r for r in inventory['runtimes'] if r['identifier'] == key and
                   r.get('isAvailable') and '.'.join((r['version'].split('.') + ['0'])[:2]) == version]
        if len(matches) != 1:
            raise ValueError(f'Unavailable exact runtime for iOS {version}')
        selected['runtimes'] = matches
    elif not any('iPhone' in row['name'] and row.get('isAvailable', True) for row in rows):
        raise ValueError(f'No available iPhone on iOS {version}. Install this simulator runtime in Xcode.')
    return choose(selected, os.getenv('SIMULATOR_DEVICE', '').strip(), version)


# The simulator audio process can insert this entire line between any two
# bytes of XCTest output (including "Er" and "ror Domain="). Match the
# specific diagnostic and its own newline only. Preserve raw .log artifacts.
LOUDNESS = re.compile(
    r'20\d\d-\d\d-\d\d \d\d:\d\d:\d\d\.\d{6}[+-]\d{4} SeatSwarm\[\d+:\d+\] '
    r'\[AQ\] +LoudnessManager\.mm:(?:1215  IsHardwareSupported: no plist loaded, returning false|'
    r'1673  \[static\] IsHardwareSupported: no plist loaded, disallowing hardware)\r?\n')


# Xcode 27.2 can also insert this exact standalone SeatSwarm audio
# diagnostic in the middle of an XCTest name. Never match arbitrary
# diagnostics, other senders, incomplete records or error suffixes.
AUDIO_RATE = re.compile(
    r'20\d\d-\d\d-\d\d \d\d:\d\d:\d\d\.\d{6}[+-]\d{4} SeatSwarm\[\d+:\d+\] '
    r'\[carc\] Message send exceeds rate-limit threshold and will be dropped\. '
    r'\{ reporterID=0, rateLimit=32hz \}\r?\n')


def xctest_transcript(log):
    log = LOUDNESS.sub('', AUDIO_RATE.sub('', log))
    # Xcode merges unified logging and XCTest stdout. A timestamp may be
    # appended directly to a version, or a case event to an Apple log line.
    log = re.sub(r"(?<=\d)(?=20\d\d-\d\d-\d\d \d\d:\d\d:\d\d)", "\n", log)
    return re.sub(r"(?<=[^\n])(?=Test Case '-\[SeatSwarmStoreTests\.)", "\n", log)


def observe(log, selection, version, rc):
    # Every live full suite, including the 26.5 sentinel, needs all 17 cases.
    # An old transcript cannot set its own expected count.
    return _observe(log, selection, version, rc, CASES)


def archived_observation(log, selection, version, rc):
    """Replay the 15-case transcripts from Builds 8–9. Never used by a release job."""
    return _observe(log, selection, version, rc, ORIGINAL_CASES)


def _observe(log, selection, version, rc, cases):
    log = xctest_transcript(log)
    passes = re.findall(r"Test Case '[^'\n]*\b(test\w+)\]' passed", log)
    passed = set(passes)
    required = {selection} if selection != 'full' else set(cases)
    stamps = re.findall(r'INV-158 writable catalog verified on iOS (\d+\.\d+)', log)
    settled = log.count('No unfinished journey transactions.')
    finish_errors = log.count('Error finishing transaction')
    code3 = len(re.findall(r'SKInternalErrorDomain Code=3\b', log))
    reasons = []
    if rc or not re.search(r'(?m)^\*\* TEST (?:EXECUTE )?SUCCEEDED \*\*\s*$', log):
        reasons.append('XCTest did not succeed')
    if cases == CASES and (finish_errors or 'Unfinished at teardown' in log):
        reasons.append('Full Journey acknowledgement failure or late delivery')
    if code3:
        reasons.append('SKInternalErrorDomain Code=3')
    if required - passed:
        reasons.append('missing ' + ' '.join(sorted(required - passed)))
    if selection != 'full' and (passed - required or not re.search(r'Executed 1 tests?, with 0 failures', log)):
        reasons.append('isolation count mismatch')
    if (not complete_success(log, required) or len(passes) != len(required) or passed != required or
            not re.search(rf'Executed {len(required)} tests?, with 0 failures',log) or
            re.search(r"Test Case '[^'\n]+' (failed|skipped)|TEST (?:EXECUTE )?FAILED", log)):
        reasons.append('exact case count or execution status mismatch')
    if set(stamps) != {version} or len(stamps) != len(required & STORE_CASES):
        reasons.append('writable fixture or runtime unverified')
    if settled != sum(SETTLEMENTS.get(case, 0) for case in required):
        reasons.append('settlement observation count mismatch')
    if not settled and selection != 'testCancelIsSilent':
        reasons.append('no settlement observation')
    result = 'FAIL' if reasons else 'PASS'
    if version == '26.5' and known_setup(log,required,rc):
        result = 'FB22237318'
        reasons = ['iOS 26.5 pre-purchase configuration failure only']
    return dict(result=result, exit=rc, passes=len(passed),
                writable_checks=len(stamps), settlements=settled, finish_errors=finish_errors,
                code_3=code3, reason=' / '.join(reasons))


def run_one(folder, version, udid, iteration, selection, *, prebuilt=False):
    stem = f'iOS-{version}-{iteration}-{selection}'
    logfile = folder / f'{stem}.log'
    result = folder / f'{stem}.xcresult'
    # A shared derived data directory reuses compilation. Do not share a test process.
    action = 'test-without-building' if prebuilt else 'test'
    cmd = [sys.executable, '-B', 'ci/timed.py', '1200', 'xcrun', 'xcodebuild', action,
           '-project', 'SeatSwarm.xcodeproj', '-scheme', TARGET, '-configuration', 'Debug',
           '-sdk', 'iphonesimulator', '-destination', f'platform=iOS Simulator,id={udid}',
           '-destination-timeout', '180', '-parallel-testing-enabled', 'NO', '-enableCodeCoverage', 'NO',
           '-derivedDataPath', str(ROOT / '.ios-build' / f'StoreMatrix-{version}'),
           '-resultBundlePath', str(result)]
    if selection != 'full':
        cmd.append(f'-only-testing:{TARGET}/PassStoreTests/{selection}')
    label = 'row' if iteration else 'cold-start'
    print('INV-158 starting', stem, action, flush=True)
    code3_seen = False
    with logfile.open('wb') as stream, subprocess.Popen(
            cmd, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as proc:
        for raw in proc.stdout:
            stream.write(raw)
            if not code3_seen and b'SKInternalErrorDomain Code=3' in raw:
                print('INV-158', stem, 'SKInternalErrorDomain Code=3', flush=True)
                code3_seen = True
    log = logfile.read_text(encoding='utf8', errors='replace')
    row = dict(runtime=version, iteration=iteration, selection=selection, log=logfile.name)
    row.update(observe(log, selection, version, proc.returncode))
    reported = set()
    for line in log.splitlines():
        if line.startswith('Test Case ') and ' started.' not in line:
            print(line[:400])
        elif ('error:' in line or 'SKInternalErrorDomain' in line or 'Error finishing transaction' in line
              or 'INV-158 writable' in line or 'timed out after' in line):
            message = re.sub(r'^.*?\[SKTestSession\] ', '', line)[:400]
            if message not in reported and len(reported) < 18:
                reported.add(message)
                print(message)
    print('INV-158 ' + label + ' ' + json.dumps(row, sort_keys=True), flush=True)
    return row


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('version')
    parser.add_argument('--destination',action='store_true')
    parser.add_argument('logs', type=Path)
    args = parser.parse_args()
    version, folder = args.version, args.logs.resolve()
    if (not re.fullmatch(r'\d+\.\d+',version) or
            (version not in ('26.2','26.5') and tuple(map(int,version.split('.'))) < (26,6))):
        parser.error('Use the paired iOS 26.2, newest >=26.6, or 26.5 sentinel')
    inventory = json.loads((folder / 'available.json').read_text())
    udid = destination(inventory, version)
    if args.destination:
        print(udid)
        return 0
    rows = []
    # Cold-start cancellation establishes the first storefront connection on
    # both runtimes without a purchase. Keep its result separate from all nine
    # observations. Only reuse the binary when XCTest entered the test host.
    probe = run_one(folder, version, udid, 0, 'testCancelIsSilent')
    prebuilt = bool(probe['writable_checks'])
    with (folder / f'store-{version}.csv').open('x', encoding='utf8', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator='\n')
        writer.writeheader()
        writer.writerow(probe)
        stream.flush()
        for iteration in range(1, 4):
            for selection in MATRIX:
                row = run_one(folder, version, udid, iteration, selection, prebuilt=prebuilt)
                rows.append(row)
                writer.writerow(row)
                stream.flush()
    passed = sum(row['result'] == 'PASS' for row in rows)
    outcomes = [probe['result'], *(row['result'] for row in rows)]
    ok = accepted(version, outcomes)
    status = 'PASS' if ok else 'FAIL'
    for row in rows:
        if row['selection'] == 'full':
            print(f"INV-171 iOS {version} suite {row['iteration']} · {row['result']} · "
                  f"{row['passes']}/{len(CASES)} cases · {row['writable_checks']}/{len(STORE_CASES)} "
                  f"catalog checks · {row['settlements']}/{sum(SETTLEMENTS.values())} settlements")
    if version == '26.5':
        print(f'INV-166 sentinel {status} · {outcomes.count("FB22237318")}/10 FB22237318 '
              f'including cold probe, {passed}/9 ordinary successes. No blocking runtime credit.')
    else:
        print(f'INV-166 iOS {version} {status} · {passed}/9 runs (refund, owned restore, full suite x3)')
    return int(not ok)


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (KeyError, ValueError, OSError) as exc:
        sys.exit(f'INV-158 FAIL · {exc}')
