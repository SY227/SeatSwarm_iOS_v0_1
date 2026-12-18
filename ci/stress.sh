#!/bin/bash
# Isolated simulator stress room. A shortened run only checks instrumentation.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$ROOT/ci/xcode-common.sh"
SEAT_QA_LIMITS=1
exec 3>&2
duration="${STRESS_SECONDS:-300}"
if [[ ! "$duration" =~ ^[1-9][0-9]{0,2}$ ]] || (( duration < 5 || duration > 300 )); then
    echo 'STRESS_SECONDS must be a whole number between 5 and 300.' >&2
    exit 2
fi
seat_setup stress
python3 -B "$ROOT/ci/profile_source.py" "$LOGS"
seat_install Release
data="$(seat_limit 60 xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)"
documents="$data/Documents"
rm -f "$documents/FrameWork.json" "$documents/ClarityTiming.json" "$documents/StressProfile.json" "$documents/TourReady.txt"
seat_launch -qaTour -qaStress -stressSeconds "$duration" | tee "$LOGS/launch.log"
deadline=$((SECONDS + duration + 90))
while (( SECONDS < deadline )); do
    if [[ -s "$documents/StressProfile.json" ]]; then
        cp "$documents/FrameWork.json" "$documents/ClarityTiming.json" "$LOGS/"
        python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["tasks"])' "$LOGS/ClarityTiming.json"
        cp "$documents/StressProfile.json" "$LOGS/StressProfile.json"
        rc=0
        python3 -B "$ROOT/ci/ost_runtime.py" diagnostics --profiles "$LOGS" --simulator "$SIM_ID" || rc=1
        python3 "$ROOT/ci/stress.py" "$LOGS/StressProfile.json" "$duration" | tee "$LOGS/metrics.txt" || rc=1
        python3 "$ROOT/tests/regressions/ClaritySpans.py" "$LOGS/ClarityTiming.json" || rc=1
        exit "$rc"
    fi
    if [[ -s "$documents/TourReady.txt" ]] && grep -q FAIL "$documents/TourReady.txt"; then
        cat "$documents/TourReady.txt" >&2
        exit 1
    fi
    sleep 1
done
echo 'Stress room failed to export its profile.' >&2
exit 1
