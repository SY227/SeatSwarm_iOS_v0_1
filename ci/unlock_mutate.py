#!/usr/bin/env python3
"""UG-4. Prove that the real package XCTest entry and ownership checks reject four regressions."""
from pathlib import Path
import argparse
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
FILE = Path('stageio/DailySeat.swift')
TEST = Path('tests/properties/INV-133.swift')
ACCESS = 'testINV133EveryEntryContext'
RESTORE = 'testINV141OnlyRevocationRemovesOwnership'
EDIT = (
    ('Early paywall', r'\bid\s*>\s*8\b', 'id > 6', ACCESS),
    ('Paid Daily Seat', r'!daily\s*&&\s*', '', ACCESS),
    ('Gate inside play', r'!inRoom\s*&&\s*', '', ACCESS),
    ('Empty restore clears ownership', r'case\s+\.empty\s*:\s*return\s+self\b', 'case .empty: return .free', RESTORE),
)

# Compile the same source modules and XCTest file as the release package.
# No need to copy the app, asset banks, CLI tools or unrelated regression suites.
PACKAGE = """// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "UnlockMutations", targets: [
    .target(name: "SeatCore", path: "core", exclude: ["Venues"]),
    .target(name: "SeatFlow", dependencies: ["SeatCore"], path: "flow"),
    .target(name: "StageIO", dependencies: ["SeatCore"], path: "stageio"),
    .testTarget(name: "SeatCoreTests", dependencies: ["SeatCore","SeatFlow","StageIO"], path: "tests")
])
"""


def mutate(source, old, new):
    changed, count = re.subn(old, new, source)
    if count != 1 or changed == source:
        raise ValueError(f"Expected a single edit for {old!r}, found {count}")
    return changed


def test(base, names):
    return subprocess.run(['swift', 'test', '-c', 'release', '--filter', '|'.join(names)],
                          cwd=base, timeout=600, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


def result(log, method, status):
    return re.search(r'Test Case .*EntitlementTests.*' + re.escape(method) + r'.* ' + status, log)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--preflight', action='store_true', help='Validate edit sites without claiming test outcomes')
    args = parser.parse_args()
    original = (ROOT / FILE).read_text()
    mutations = [(title, mutate(original, pattern, new), case) for title, pattern, new, case in EDIT]
    for case in [ACCESS, RESTORE]:
        if 'func ' + case + '(' not in (ROOT / TEST).read_text():
            sys.exit(f'Missing XCTest {case}')
    if args.preflight:
        print('UG-4 found four unique edit sites. No mutations executed.')
        return
    with tempfile.TemporaryDirectory(prefix='seat-unlock-') as temporary:
        work = Path(temporary)
        (work / 'Package.swift').write_text(PACKAGE)
        for folder in ['stageio', 'core', 'flow']:
            shutil.copytree(ROOT / folder, work / folder)
        (work / TEST).parent.mkdir(parents=True)
        shutil.copyfile(ROOT / TEST, work / TEST)
        initial = test(work, [ACCESS, RESTORE])
        if initial.returncode or not all(result(initial.stdout, m, 'passed') for m in [ACCESS, RESTORE]):
            sys.exit('UG-4 clean test baseline failed or skipped a case.\n' + initial.stdout[-5000:])
        print('UG-4 both unmodified XCTest controls passed.', flush=True)
        for label, text, method in mutations:
            (work / FILE).write_text(text)
            trial = test(work, [method])
            out = trial.stdout
            # A compile failure, timeout, crash or an unrelated failed test has no credit.
            if (trial.returncode != 1 or 'Build complete!' not in out or 'unexpected signal' in out
                    or not result(out, method, 'failed') or 'XCTAssertEqual failed' not in out):
                sys.exit(f'UG-4 {label} survived or failed outside {method}.\n' + out[-5000:])
            failure = next(s for s in out.splitlines() if 'XCTAssertEqual failed' in s)
            print(f'UG-4 rejected {label} with {method}. {failure.split("XCTAssertEqual failed", 1)[1][:100]}',
                  flush=True)
        print('UG-4 passed 4 of 4 isolated mutations.')


if __name__ == '__main__':
    main()
