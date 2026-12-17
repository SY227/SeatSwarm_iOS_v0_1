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
CASES = (
    'testRefundRelocks', 'testRestoreOwned', 'testRestoreEmpty', 'testCancelIsSilent',
    'testPurchaseFailure', 'testAlreadyOwned', 'testRestoreFailurePreservesOwnership',
    'testPurchaseOpensStopNine', 'testTicketTapStartsThePaidRoom', 'testOfflineKnownAndNew',
    'testPendingThenApproved', 'testTicketDoesNotStartOrOverwriteThePendingRoom',
    'testFreeAlbumAndArchiveHaveNoStoreDependency', 'testAlbumAndFreeSettingsLayout',
    'testTicketFrames',
)
MATRIX = ('testRefundRelocks', 'testRestoreOwned', 'full')
FIELDS = ('runtime', 'iteration', 'selection', 'result', 'exit', 'passes',
          'writable_checks', 'settlements', 'finish_errors', 'code_3', 'log', 'reason')


def destination(inventory, version):
    key = 'com.apple.CoreSimulator.SimRuntime.iOS-' + version.replace('.', '-')
    rows = inventory['devices'].get(key, [])
    if not any('iPhone' in row['name'] and row.get('isAvailable', True) for row in rows):
        raise ValueError(f'No available iPhone on iOS {version}. Install this simulator runtime in Xcode.')
    # Restrict discovery to a single runtime; a nearby SDK version cannot substitute.
    return choose({'devices': {key: rows}}, os.getenv('SIMULATOR_DEVICE', '').strip(), version)


def observe(log, selection, version, rc):
    passed = set(re.findall(r"Test Case '[^'\n]*\b(test\w+)\]' passed", log))
    required = {selection} if selection != 'full' else set(CASES)
    stamps = re.findall(r'INV-158 writable catalog verified on iOS (\d+\.\d+)', log)
    settled = log.count('No unfinished journey transactions.')
    finish_errors = log.count('Error finishing transaction')
    code3 = len(re.findall(r'SKInternalErrorDomain Code=3\b', log))
    reasons = []
    if rc or not re.search(r'(?m)^\*\* TEST (?:EXECUTE )?SUCCEEDED \*\*\s*$', log):
        reasons.append('XCTest did not succeed')
    if code3:
        reasons.append('SKInternalErrorDomain Code=3')
    if required - passed:
        reasons.append('missing ' + ' '.join(sorted(required - passed)))
    if selection != 'full' and (passed - required or not re.search(r'Executed 1 tests?, with 0 failures', log)):
        reasons.append('isolation count mismatch')
    if set(stamps) != {version}:
        reasons.append('writable fixture or runtime unverified')
    if not settled and selection != 'testCancelIsSilent':
        reasons.append('no settlement observation')
    return dict(result='FAIL' if reasons else 'PASS', exit=rc, passes=len(passed),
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
    parser.add_argument('version', choices=['26.2', '26.5'])
    parser.add_argument('logs', type=Path)
    args = parser.parse_args()
    version, folder = args.version, args.logs.resolve()
    inventory = json.loads((folder / 'available.json').read_text())
    udid = destination(inventory, version)
    rows = []
    # Cold-start cancellation establishes the first storefront connection on
    # both runtimes without a purchase. Keep its result separate from all nine
    # observations. Only reuse the binary when XCTest entered the test host.
    probe = run_one(folder, version, udid, 0, 'testCancelIsSilent')
    prebuilt = bool(probe['writable_checks'])
    with (folder / f'store-{version}.csv').open('x', encoding='utf8', newline='') as stream:
        writer = csv.DictWriter(stream, fieldnames=FIELDS, lineterminator='\n')
        writer.writeheader()
        for iteration in range(1, 4):
            for selection in MATRIX:
                row = run_one(folder, version, udid, iteration, selection, prebuilt=prebuilt)
                rows.append(row)
                writer.writerow(row)
                stream.flush()
    passed = sum(row['result'] == 'PASS' for row in rows)
    status = 'PASS' if passed == 9 else 'FAIL'
    print(f'INV-158 iOS {version} {status} · {passed}/9 runs (refund, owned restore, full suite x3)')
    return int(passed != 9 or probe['result'] != 'PASS')


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (KeyError, ValueError, OSError) as exc:
        sys.exit(f'INV-158 FAIL · {exc}')
