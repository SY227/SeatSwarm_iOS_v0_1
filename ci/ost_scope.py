"""INV-195. Verify a checkout or an extracted delivery against the Build 10 distribution."""
import os
from pathlib import Path
import re
import sys

import build10_scope as scope
import evidence

ROOT = scope.ROOT
PIN = '0da547dc8932d26d43db26de132913a47d8d4bf9a0b880c8e1c23fa08c947f5d'
REVIEW = set("""
CHANGELOG.md README.md Makefile SeatSwarm.xcodeproj/project.pbxproj
tools/make_project.py tools/package.py ci/release_identity.py ci/check-package.py
ci/build10_scope.py ci/release_check.py .github/workflows/clarity.yml tests/regressions/OSTProfiles.py ci/performance.sh ci/stress.sh ci/release_metrics.py
ci/release_lint.py ci/swift-linux.sh ci/unlock_acceptance.py ci/unlock_scope.py ci/upgrade_check.py
ci/ost_approval.py ci/ost_levels.py ci/ost_runtime.py ci/ost_rush.sh ci/OSTRush.swift
ci/ost_scope.py ci/ost_install.py docs/decisions.md docs/invariants.md docs/Verification-OST-v2-install.md
tools/audio/drive_check.py tests/regressions/OSTDuration.py
tools/ost/lint.py tools/ost/takes.py tools/ost/check_release.py tools/ost/integrate.py
docs/ost/integration/listening.csv docs/Captures/manifest.json
""".split()) | {'docs/Captures/' + n for n in evidence.REQUIRED}


# Build 11 already passed the original Build 10 checks. Preserve both
# comparisons and admit only the targeted D97–99 delta on top.
RELEASE_FIXES = set("""
CHANGELOG.md README.md SeatSwarm.xcodeproj/project.pbxproj
tools/make_project.py tools/package.py ci/release_identity.py ci/check-package.py
ci/build10_scope.py ci/release_lint.py ci/ost_scope.py ci/ost_install.py
ci/ost_runtime.py ci/settlement_mutations.py ci/upgrade_check.py ci/unlock_acceptance.py
SeatSwarmStoreTests/PassStoreTests.swift tests/regressions/CueDispatch.py
tests/regressions/Build12Traces.py tests/regressions/Build12Traces.json
tests/regressions/PendingApproval.py tests/regressions/StagePresentation.py
tests/regressions/WinningLanding.py docs/decisions.md docs/invariants.md
docs/evidence/build12/build11.sha256 docs/evidence/build12/README.md
docs/Captures/manifest.json
""".split()) | set(scope.FIXES) | {'docs/Captures/' + n for n in evidence.REQUIRED}


# D100–103. All other files, including both soundtrack banks, the manifest,
# StoreKit tests and the listening sheet, must match bc90cbd byte for byte.
BUILD14 = set("""
CHANGELOG.md README.md SeatSwarm.xcodeproj/project.pbxproj
tools/make_project.py tools/package.py ci/release_identity.py ci/check-package.py
ci/README.md ci/build10_scope.py ci/release_lint.py ci/ost_scope.py ci/ost_install.py
ci/ost_runtime.py ci/ost_rush.sh ci/performance.sh ci/xcode-common.sh
ci/upgrade_check.py ci/unlock_acceptance.py ci/mac-qa.sh ci/store-capture.sh ci/unlock-gallery.sh
ci/evidence.py tests/regressions/RushCPU.py tests/regressions/RushCPU.json
tests/regressions/RushFrame.py tests/regressions/OSTReuse.py tests/regressions/Gallery14.py
docs/decisions.md docs/invariants.md docs/Captures/manifest.json docs/Captures/README.md
docs/evidence/build14/build12.sha256 docs/evidence/build14/README.md
docs/evidence/ost-v2-install/swarm/live.sh docs/evidence/ost-v2-install/swarm/summary.py
docs/evidence/ost-v2-install/swarm/README.md
""".split()) | set(scope.FIXES14) | {'docs/Captures/' + n for n in evidence.REQUIRED}


FOLLOW_UP = set("""
CHANGELOG.md README.md SeatSwarm.xcodeproj/project.pbxproj
tools/make_project.py tools/package.py ci/check-package.py ci/release_identity.py
ci/upgrade_check.py ci/unlock_acceptance.py ci/release_lint.py
docs/evidence/build15/README.md docs/Captures/manifest.json
ci/build10_scope.py ci/ost_scope.py ci/ost_install.py docs/decisions.md
docs/evidence/build14/follow-up/build14.sha256 docs/evidence/build14/follow-up/concert.json
tests/regressions/ConcertChange.py tests/regressions/ConcertOrder.py
tests/regressions/ConcertTicket.py tests/regressions/SettlementQueue.py
""".split()) | set(scope.FOLLOW_UP) | {'docs/Captures/' + n for n in evidence.REQUIRED}


BUILD16 = set("""
CHANGELOG.md README.md SeatSwarm.xcodeproj/project.pbxproj
tools/make_project.py tools/package.py ci/release_identity.py ci/check-package.py
ci/build10_scope.py ci/ost_scope.py ci/ost_install.py ci/release_lint.py
ci/upgrade_check.py ci/unlock_acceptance.py docs/Captures/manifest.json
docs/decisions.md docs/evidence/build16/README.md docs/evidence/build16/build15.sha256
tests/regressions/ConcertFooter.py tests/regressions/ConcertFooter.json
tests/regressions/ConcertBurst.py
""".split()) | set(scope.END_FRAME) | {'docs/Captures/' + n for n in evidence.REQUIRED}


BUILD17 = set("""
.github/workflows/clarity.yml
CHANGELOG.md
README.md
ci/build10_scope.py
ci/check-package.py
ci/clarity_lint.py
ci/evidence.py
ci/frame_work.py
ci/mac-qa.sh
ci/ost_install.py
ci/ost_runtime.py
ci/ost_scope.py
ci/performance.sh
ci/release_identity.py
ci/release_lint.py
ci/release_metrics.py
ci/store-capture.sh
ci/unlock-gallery.sh
ci/unlock_acceptance.py
ci/unlock_scope.py
ci/upgrade_check.py
ci/upgrade_gallery.py
docs/Captures/README.md
docs/decisions.md
docs/evidence/build17/README.md
docs/evidence/build17/build16.sha256
docs/evidence/build17/frozen/SeatSwarm.xcodeproj/project.pbxproj
docs/evidence/build17/frozen/docs/ost/SeatSwarm_Suno_Prompts.txt
docs/evidence/build17/frozen/docs/ost/routing.csv
docs/evidence/build17/frozen/tools/ost/routes.json
docs/evidence/build17/frozen/tools/ost/routing.py
docs/evidence/build17/slow-frames-after.md
docs/evidence/build17/slow-frames-before.md
docs/invariants.md
docs/ost/SeatSwarm_Suno_Prompts.txt
docs/ost/routing.csv
tests/regressions/ArrivalFeedback.py
tests/regressions/ArrivalFeedbackTests.swift
tests/regressions/ConcertVisibility.py
tests/regressions/Gallery14.py
tests/regressions/GuidedRideTests.swift
tests/regressions/HUDReuse.py
tests/regressions/IdleConcert.json
tests/regressions/JourneyResetTests.swift
tests/regressions/JourneyStorage.py
tests/regressions/MenuMusic.py
tests/regressions/OSTReuse.py
tests/regressions/ReadingBoundary.py
tests/regressions/ReadingChangesTests.swift
tests/regressions/TicketRedraw.py
tests/regressions/ViewWindowsTests.swift
tools/make_project.py
tools/ost/routes.json
tools/ost/routing.py
tools/package.py
docs/Captures/manifest.json
""".split()) | set(scope.PLAYTEST) | {'docs/Captures/' + n for n in evidence.REQUIRED}


def index(path):
    rows = {}
    for line in path.read_text().splitlines():
        digest, name = line.split('  ', 1)
        p = Path(name)
        if (not re.fullmatch('[0-9a-f]{64}', digest) or name in rows or not name
                or p.is_absolute() or '..' in p.parts or name != p.as_posix()):
            raise ValueError('Invalid checksum entry ' + name)
        rows[name] = digest
    return rows


def files():
    for folder, subdirs, names in os.walk(ROOT):
        path = Path(folder)
        if path == ROOT:
            subdirs[:] = [d for d in subdirs if d not in (
                '.git', '.ios-build', '.swiftpm', '.build', 'DerivedData', 'dist')]
        subdirs[:] = [d for d in subdirs if d not in ('__pycache__', 'xcuserdata', 'project.xcworkspace')]
        if any((path/d).is_symlink() for d in subdirs):
            raise ValueError('Unexpected symlink in ' + str(path))
        for name in names:
            rel = (path/name).relative_to(ROOT).as_posix()
            if (rel in ('SHA256SUMS', 'release-check.log', 'upgrade-check.log', '.git')
                    or name == '.DS_Store' or name.endswith('.xcuserstate')):
                continue
            yield rel


def check():
    baseline = scope.INSTALL/'build10.sha256'
    if scope.digest(baseline) != PIN:
        raise ValueError('Build 10 inventory changed')
    old = index(baseline)
    current = index(ROOT/'SHA256SUMS')
    actual = set(files())
    missing = (old.keys() | current.keys()) - actual
    extra = actual - current.keys()
    if missing or extra:
        raise ValueError('Missing or unindexed ' + str(sorted(missing | extra)))
    shipped16 = scope.build16()
    unexpected = (shipped16.keys() - actual) | {n for n in actual - BUILD17 if shipped16.get(n) != current[n]}
    if unexpected:
        raise ValueError('Outside Build 17 scope ' + str(sorted(unexpected)))
    previous = scope.build15()
    unexpected = (previous.keys() - actual) | {n for n in actual - BUILD16 - BUILD17 if previous.get(n) != current[n]}
    if unexpected:
        raise ValueError('Outside Build 16 scope ' + str(sorted(unexpected)))
    shipped = scope.build14()
    extra = (shipped.keys() - actual) | {n for n in actual - FOLLOW_UP - BUILD16 - BUILD17 if shipped.get(n) != current[n]}
    if extra:
        raise ValueError('Outside follow-up scope ' + str(sorted(extra)))
    parent = scope.build12()
    unreviewed = (parent.keys() - actual) | {n for n in actual - BUILD14 - FOLLOW_UP - BUILD16 - BUILD17 if parent.get(n) != current[n]}
    if unreviewed:
        raise ValueError('Outside Build 14 scope ' + str(sorted(unreviewed)))
    base = scope.build11()
    unexpected = (base.keys() - actual) | {n for n in actual - RELEASE_FIXES - BUILD14 - FOLLOW_UP - BUILD16 - BUILD17 if base.get(n) != current[n]}
    if unexpected:
        raise ValueError('Outside Build 12 scope ' + str(sorted(unexpected)))
    allowed = REVIEW | RELEASE_FIXES | BUILD14 | FOLLOW_UP | BUILD16 | BUILD17 | scope.approval()['reviewed_sha256'].keys()
    changed = {n for n in actual if old.get(n) != current[n]}
    for name in sorted(changed - allowed):
        if not name.startswith('docs/evidence/ost-v2-install/'):
            raise ValueError('Outside D91–D96 ' + name)
    for name in sorted(actual):
        if scope.digest(ROOT/name) != current[name]:
            raise ValueError('Checksum mismatch ' + name)
    scope.check()
    print(f'INV-195 PASS · {len(old)} original files · {len(actual)} checked · {len(changed)} changed or added')


if __name__ == '__main__':
    try:
        check()
    except (OSError, KeyError, ValueError) as exc:
        sys.exit('INV-195 FAIL ' + str(exc))
