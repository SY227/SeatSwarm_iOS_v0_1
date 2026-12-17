#!/bin/bash
# Use the same explicitly selected Xcode as the app runner. Never touch a device account.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$ROOT"
source "$ROOT/ci/xcode-common.sh"
exec 3>&2
SEAT_QA_LIMITS=1

store_tests() {
    local frames="${UNLOCK_TICKET_FRAMES:-$BUILD_DIR/unlock-tickets.json}"
    # The chosen simulator can boot while Xcode builds the test host.
    seat_limit 120 xcrun simctl list --json > "$LOGS/available.json"
    local udid rc
    udid="$(seat_limit 60 python3 -B ci/clarity_store.py "$SEAT_IOS" "$LOGS" --destination)"
    echo "Testing the local StoreKit configuration with iOS Simulator $udid"
    # Keep the unfiltered XCTest output, including all ticket geometry, JPEGs and failures.
    # Parse the frames only after the entire suite has run.
    rc=0
    seat_limit 1200 xcrun xcodebuild test -project SeatSwarm.xcodeproj \
        -scheme SeatSwarmStoreTests -configuration Debug -sdk iphonesimulator \
        -destination "platform=iOS Simulator,id=$udid" -destination-timeout 180 \
        -parallel-testing-enabled NO -derivedDataPath "$BUILD_DIR/UnlockTestDerived" \
        -resultBundlePath "$LOGS/store.xcresult" 2>&1 | tee "$LOGS/tests.log" || rc=$?
    echo "StoreKit test command exited $rc"
    # Print a short result index after the longer Xcode build log.
    grep -E 'Test Case .*([Pp]assStoreTests|TicketLayoutTests).* (passed|failed|skipped)|[[:space:]]error:|TEST (SUCCEEDED|FAILED)' "$LOGS/tests.log" | tail -n 35 || true
    if [[ "$rc" != 0 ]]; then return "$rc"; fi
    python3 -B - "$LOGS/tests.log" "$frames" <<'PY'
import base64
import json
from pathlib import Path
import re
import sys

log = Path(sys.argv[1]).read_text(encoding='utf-8', errors='replace')
expected = (
    "testPurchaseOpensStopNine", "testTicketTapStartsThePaidRoom", "testRestoreOwned", "testRestoreEmpty", "testCancelIsSilent",
    "testPendingThenApproved", "testPurchaseFailure", "testOfflineKnownAndNew",
    "testAlreadyOwned", "testRefundRelocks", "testRestoreFailurePreservesOwnership",
)
passed = [line for line in log.splitlines() if 'PassStoreTests' in line and 'passed' in line.lower()]
for test in expected:
    if not any(re.search(r'\b' + test + r'\b', line) for line in passed):
        sys.exit(f'No passing hosted XCTest result for {test}. Check the xcresult and tests.log.')
print(f'UG-3 verified {len(expected)} named StoreKit cases.')
frames = [json.loads(base64.b64decode(v, validate=True)) for v in re.findall(r'TicketFrame ([A-Za-z0-9+/=]+)', log)]
if len(frames) != 6:
    sys.exit(f'Expected 6 ticket frames, received {len(frames)}.')
target = Path(sys.argv[2])
target.parent.mkdir(parents=True, exist_ok=True)
target.write_text(json.dumps(frames, indent=2, sort_keys=True) + '\n')
PY
    python3 -B ci/frames.py --tickets "$frames"
}

app_build() {
    local edition="$1" condition="$2"
    local dir="$BUILD_DIR/UnlockDerived-$edition"
    local app="$dir/Build/Products/Release-iphonesimulator/SeatSwarm.app"
    echo "Building $edition"
    seat_limit 720 xcrun xcodebuild -quiet -project SeatSwarm.xcodeproj -scheme SeatSwarm \
        -configuration Release -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' \
        -derivedDataPath "$dir" ARCHS="$(uname -m)" ONLY_ACTIVE_ARCH=YES CODE_SIGNING_ALLOWED=NO \
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS=\$(inherited) $condition" build 2>&1 | tee "$LOGS/$edition.log"
    test -x "$app/SeatSwarm"
    python3 -B ci/check-package.py --bundle "$app"
    xcrun otool -L "$app/SeatSwarm" > "$LOGS/$edition.links"
    xcrun nm -u "$app/SeatSwarm" > "$LOGS/$edition.symbols"
    if [[ "$edition" == Arcade ]]; then
        if grep -i 'StoreKit' "$LOGS/$edition.links" "$LOGS/$edition.symbols"; then
            echo 'INV-144 failed. The Arcade app links or imports StoreKit.' >&2
            return 1
        fi
        echo 'INV-144 PASS. No StoreKit frameworks or imported symbols in the Arcade executable.'
    else
        grep -i 'StoreKit.framework' "$LOGS/$edition.links" || {
            echo 'Release should link the storefront. Check the build flags.' >&2
            return 1
        }
        echo 'Release includes the storefront. The local product fixture is absent.'
    fi
    shasum -a 256 "$app/SeatSwarm"
}

mode="${1:-all}"
case "$mode" in
    matrix) exec python3 -B ci/release_store.py "${2:-}" ;;
    tests) exec python3 -B ci/release_store.py 26.2 --hosted ;;
    all) python3 -B ci/release_store.py 26.2 --hosted ;;
    builds) ;;
    isolated|hosted)
        : "${SEAT_IOS:?Select a runtime via release_store.py}" "${SEAT_RUNTIME:?}" "${DEVELOPER_DIR:?}"
        requested="$DEVELOPER_DIR" ;;
    *) echo 'Usage: bash ci/unlock-mac.sh [tests|builds|all|matrix <26.2|newest|26.5>]' >&2; exit 2 ;;
esac
seat_select_xcode
if [[ -n "${requested:-}" && "${DEVELOPER_DIR:-}" != "$requested" ]]; then
    echo 'INV-166 BLOCKED · selected Xcode disappeared' >&2
    exit 2
fi
mkdir -p "$BUILD_DIR"
if [[ "$mode" == isolated ]]; then mode=matrix; fi
if [[ "$mode" == hosted ]]; then mode=tests; fi
LOGS="$(mktemp -d "$BUILD_DIR/unlock-$mode-XXXXXX")"
echo "Unlock evidence in $LOGS"
if [[ "$mode" == matrix ]]; then
    seat_limit 120 xcrun simctl list --json > "$LOGS/available.json"
    exec python3 -B ci/clarity_store.py "$SEAT_IOS" "$LOGS"
fi
if [[ "$mode" == tests ]]; then store_tests; fi
if [[ "$mode" == builds || "$mode" == all ]]; then
    app_build Release ''
    app_build Arcade SEAT_ARCADE
fi
