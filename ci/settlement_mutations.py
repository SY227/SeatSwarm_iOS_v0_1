#!/usr/bin/env python3
"""INV-172. Require a green control and three precise hosted XCTest counterexamples."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

import clarity_store
import release_store

ROOT = Path(__file__).resolve().parents[1]
STORE = Path('app/PassStore.swift')
TEST = Path('SeatSwarmStoreTests/PassStoreTests.swift')
STUDY = ROOT/'docs/evidence/build10/swarm/passstore'
CASES = {
    'launch': 'testUnfinishedAtLaunchIsSettled',
    'refresh': 'testRefreshFinishesVerifiedEntitlement',
    'approval': 'testPendingThenApproved',
}
VERSION = '26.2'


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def mutant(clean, name):
    # Delete precisely one behavior. The refresh mutant preserves the old
    # entitlement grant so a missing finish is distinguishable from lost access.
    if name == 'launch':
        pattern = r'for await result in Transaction\.unfinished\s*\{\s*await settle\(result\)\s*\}'
        replacement = '// INV-172 mutant omits launch recovery'
    elif name == 'refresh':
        pattern = r'(observed = true\s+)await settle\(result\)'
        replacement = r'\1apply(transaction)'
    elif name == 'approval':
        # N2 runs only the real Ask to Buy case with the app acknowledgement removed.
        pattern = r'await receipt\.finish\(\)'
        replacement = 'print("N2 omitted approval finish", receipt.id, receipt.purchaseDate.timeIntervalSince1970)'
    else:
        raise ValueError(name)
    changed, n = re.subn(pattern, replacement, clean)
    require(n == 1 and changed != clean, 'expected exactly one '+name+' mutation site')
    return changed


def summarize(label, source, tests):
    """Only source-policy results are portable. Never infer a StoreKit pass."""
    start = source.split('func start()')[-1].split('private func observeUpdates')[0]
    refresh = source.split('private func refresh()')[-1].split('private func loadProduct')[0]
    owner = source.split('private func settle(')[-1].split('private func apply(')[0]
    updates_only = 'guard fromUpdates else' in owner
    app = source.count('.finish()')
    harness = tests.count('.finish()')
    launch = 'Transaction.unfinished' in start and 'await settle(result)' in start and not updates_only
    entitlement = 'await settle(result)' in refresh and not updates_only
    sync = 'AppStore.sync()' in start
    reasons = []
    if app != 1 or owner.count('.finish()') != 1:
        reasons.append('no unique app owner')
    if harness:
        reasons.append('observer writes to the measured transaction history')
    if sync:
        reasons.append('launch requires a store synchronization attempt')
    if not launch:
        reasons.append('no launch drain')
    if not entitlement:
        reasons.append('no finish during refresh')
    print(f'{label} app finish sites={app}, test finish sites={harness}, launch sync={sync}, '
          f'launch settlement={launch}, refresh settlement={entitlement}')
    print(label, 'REJECT ' + ', '.join(reasons) if reasons else 'retained for hosted validation')
    return reasons


def variants(source, tests):
    require(not summarize('A', source, tests), 'the shipping candidate violates settlement policy')
    for variant in ('B', 'C'):
        with tempfile.TemporaryDirectory(prefix='seat-settlement-study-') as tmp:
            trial = Path(tmp)
            for name, text in ((STORE, source), (TEST, tests)):
                (trial/name).parent.mkdir(parents=True, exist_ok=True)
                (trial/name).write_text(text)
            patch = str(STUDY/(variant+'.patch'))
            if variant == 'B':
                # Retain the archived patch. Account for the added delivery guard
                # and sale flag, preserving each original mutation.
                old = Path(patch).read_text()
                update = '                     guard let self, !Task.isCancelled else { break }'
                new = old.replace('@@ -110,5 +110,5 @@', '@@ -110,6 +110,6 @@')
                new = new.replace(update, update+'\n                     guard await self.published(event) else { continue }')
                new = new.replace('result: VerificationResult<Transaction>',
                                  'result: VerificationResult<Transaction>, sale: Bool = false')
                patch = str(trial/'B.patch')
                Path(patch).write_text(new)
            subprocess.run(['git', 'apply', '--whitespace=error-all', patch], cwd=trial, check=True)
            reasons = summarize(variant, (trial/STORE).read_text(), (trial/TEST).read_text())
            cause = 'synchronization' if variant == 'B' else 'observer writes'
            require(any(cause in reason for reason in reasons), 'unexpected variant '+variant)
            subprocess.run(['git', 'apply', '-R', patch], cwd=trial, check=True)
            require((trial/STORE).read_text() == source and (trial/TEST).read_text() == tests,
                    'failed to restore trial copy')
            print(variant, 'patch applied and removed. Both files match A byte for byte.')


def events(log):
    return [event.groups() for line in log.splitlines() if (event := clarity_store.CASE.match(line))]


def detected(raw, rc, name):
    case = CASES[name]
    log = clarity_store.xctest_transcript(raw)
    if (rc != 65 or not re.search(r'(?m)^\*\* TEST (?:EXECUTE )?FAILED \*\*\s*$', log)
            or events(log) != [('PassStoreTests', case, status) for status in ('started', 'failed')]):
        return False
    if ('SKInternalErrorDomain' in log or 'Error finishing transaction' in log
            or 'QA timed out' in log or 'unexpected exit' in log or 'BUILD FAILED' in log
            or 'No unfinished journey transactions.' in log or '** TEST SUCCEEDED **' in log
            or '** TEST EXECUTE SUCCEEDED **' in log
            or log.count('INV-158 writable catalog verified on iOS '+VERSION) != 1
            or log.count('INV-166 storefront active') != 1):
        return False
    failures = [line for line in log.splitlines() if ': error:' in line or line.startswith('error:')]
    if not failures or not all('PassStoreTests.swift:' in line and
                               f'-[SeatSwarmStoreTests.PassStoreTests {case}]' in line
                               for line in failures):
        return False
    if name == 'approval':
        omitted = re.findall(r'(?m)^N2 omitted approval finish (\d+ [\d.]+)$', log)
        remaining = re.findall(r'(?m)^Unfinished at teardown (\d+ [\d.]+)$', log)
        if (len(omitted) != 1 or omitted != remaining
                or 'Ask to Buy before approval unfinished' not in log
                or 'Ask to Buy after approval unfinished' not in log):
            return False
        expected = 'Full Journey still has an unfinished transaction'
    else:
        expected = f'INV-171 {name} did not settle the unfinished transaction'
    if len(failures) != 1 or not failures[0].rstrip().endswith(expected):
        return False
    return bool(re.search(rf'Executed 1 tests?, with {len(failures)} failures? \(0 unexpected\)', log))


def transcript_controls():
    for name, case in CASES.items():
        title = f'-[SeatSwarmStoreTests.PassStoreTests {case}]'
        text = (f"Test Case '{title}' started.\nINV-158 writable catalog verified on iOS {VERSION}\n"
                f"INV-166 storefront active\nPassStoreTests.swift:999: error: {title} : "
                f"failed - INV-171 {name} did not settle the unfinished transaction\nTest Case '{title}' failed (1 second).\n"
                "Executed 1 test, with 1 failure (0 unexpected)\n** TEST FAILED **\n")
        if name == 'approval':
            text = text.replace('PassStoreTests.swift:999:',
                                'Ask to Buy before approval unfinished []\nAsk to Buy after approval unfinished [0]\n'
                                'N2 omitted approval finish 0 1234.567\nPassStoreTests.swift:999:')
            text = text.replace('INV-171 approval did not settle the unfinished transaction',
                                'Full Journey still has an unfinished transaction\nUnfinished at teardown 0 1234.567')
            for bad in ('before approval', 'after approval', 'omitted approval', 'Unfinished at teardown 0'):
                require(not detected(text.replace(bad, 'incorrect'), 65, name), 'invalid approval evidence')
        require(detected(text, 65, name), 'expected mutation transcript rejected')
        for invalid in [text.replace('INV-171 '+name, 'fixture setup').replace('Full Journey still has', 'Fixture has'),
                        text.replace('did not settle', 'did settle').replace('still has', 'never had'),
                        text.replace(case, 'testUnrelated'), text.replace('failed (1', 'passed (1'),
                        text.replace('INV-166 storefront active', 'SKInternalErrorDomain Code=3'),
                        text.replace('Executed 1 test', 'Executed 2 tests'),
                        text.replace('0 unexpected', '1 unexpected'),
                        text+'No unfinished journey transactions.\n',
                        text+'** TEST SUCCEEDED **\n',
                        text+'Build.swift:1: error: compile failure\n']:
            require(not detected(invalid, 65, name), 'false mutation credit')
        for status in (0, 1, 124):
            require(not detected(text, status, name), 'wrong exit status credited')


def run(work, out, device, name, tests):
    log = out/(name+'.log')
    args = [sys.executable, '-B', str(ROOT/'ci/timed.py'), '1200', 'xcrun', 'xcodebuild', 'test',
            '-project', 'SeatSwarm.xcodeproj', '-scheme', 'SeatSwarmStoreTests',
            '-configuration', 'Debug', '-sdk', 'iphonesimulator',
            '-destination', 'platform=iOS Simulator,id='+device, '-destination-timeout', '180',
            '-parallel-testing-enabled', 'NO', '-enableCodeCoverage', 'NO',
            '-derivedDataPath', str(work/'DerivedData'), '-resultBundlePath', str(out/(name+'.xcresult'))]
    args.extend('-only-testing:SeatSwarmStoreTests/PassStoreTests/'+case for case in tests)
    print('Starting', name, ' '.join(tests), flush=True)
    with log.open('wb') as stream:
        status = subprocess.run(args, cwd=work, stdout=stream, stderr=subprocess.STDOUT).returncode
    text = log.read_text(errors='replace')
    for line in text.splitlines():
        if line.startswith('Test Case ') or ': error:' in line or 'INV-171' in line or line.startswith('** TEST'):
            print(line[:400])
    return text, status


def hosted(sources):
    parent = ROOT/'.ios-build'
    parent.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(prefix='settlement-mutations-', dir=parent))
    print('Settlement evidence', out, flush=True)
    match, _ = release_store.inventory(VERSION, out/'inventory.json')
    if not match:
        print('INV-172 BLOCKED missing Xcode and simulator pair', VERSION)
        return 2
    os.environ.update(DEVELOPER_DIR=str(match[3]), SEAT_RUNTIME=match[4], SEAT_IOS=VERSION)
    available = release_store.read(match[3], 'simctl', 'list', '--json')
    device = clarity_store.destination(json.loads(available), VERSION)
    record = {'commit': os.getenv('GITHUB_SHA'), 'runtime': match[4], 'xcode': str(match[3]), 'tests': {}}
    with tempfile.TemporaryDirectory(prefix='seat-mutants-') as tmp:
        work = Path(tmp)
        for folder in ('app', 'core', 'stageio', 'flow', 'content', 'tuning', 'config', 'replays/golden',
                       'SeatSwarmStoreTests', 'SeatSwarm.xcodeproj'):
            shutil.copytree(ROOT/folder, work/folder)
        for name, source in sources.items():
            (work/STORE).write_text(source)
            cases = list(CASES.values()) if name == 'control' else [CASES[name]]
            text, rc = run(work, out, device, name, cases)
            if name == 'control':
                log = clarity_store.xctest_transcript(text)
                ok = (rc == 0 and clarity_store.complete_success(log, set(cases)) and
                      f'Executed {len(cases)} tests, with 0 failures' in log and
                      bool(re.search(r'(?m)^\*\* TEST (?:EXECUTE )?SUCCEEDED \*\*\s*$', log)) and
                      'Error finishing transaction' not in log and
                      'Unfinished at teardown' not in log and
                      log.count('INV-158 writable catalog verified on iOS '+VERSION) == len(cases))
            else:
                ok = detected(text, rc, name)
            record['tests'][name] = dict(cases=cases, exit=rc, expectedOutcome=ok,
                                         sourceSHA256=hashlib.sha256(source.encode()).hexdigest())
            (out/'verdict.json').write_text(json.dumps(record, indent=2)+'\n')
            require(ok, f'{name} did not produce the expected hosted verdict. See {out}/{name}.log')
    print('INV-172 and N2 PASS three clean controls and three specific mutation failures observed.')
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--portable', action='store_true')
    args = parser.parse_args()
    transcript_controls()
    clean = (ROOT/STORE).read_text()
    sources = {'control': clean, **{name: mutant(clean, name) for name in CASES}}
    test = (ROOT/TEST).read_text()
    for name, case in CASES.items():
        assertion = ('Full Journey still has an unfinished transaction' if name == 'approval' else 'INV-171 '+name)
        require('func '+case+'(' in test and assertion in test, 'missing assertion for '+case)
    variants(clean, test)
    if args.portable:
        print('PASS three unique source edits and synthetic transcript controls including N2.')
        print('INV-172 SKIPPED hosted execution requires Xcode and an iOS simulator.')
        return 0
    if sys.platform != 'darwin':
        print('INV-172 BLOCKED use --portable for source-only checks outside macOS.')
        return 2
    return hosted(sources)


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (ValueError, OSError, subprocess.SubprocessError) as exc:
        sys.exit('INV-172 FAIL '+str(exc))
