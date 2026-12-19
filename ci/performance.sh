#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$ROOT/ci/xcode-common.sh"
SEAT_QA_LIMITS=1
exec 3>&2
seat_setup performance
python3 -B "$ROOT/ci/profile_source.py" "$LOGS"
seat_install Release --profile
# This receipt proves build identity only. Grade the Concert and the soundtrack
# independently so an over-budget frame cannot suppress seven valid trials.
seat_concert_receipt > "$DERIVED/concert.receipt"
data="$(seat_limit 60 xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)"
documents="$data/Documents"
rm -f "$documents/FrameWork.json" "$documents/ClarityTiming.json" "$documents/Performance.json" "$documents/TourReady.txt"
seat_launch -qaTour -qaPerformance | tee "$LOGS/launch.log"
deadline=$((SECONDS + 420))
while (( SECONDS < deadline )); do
    if [[ -s "$documents/Performance.json" ]]; then
        cp "$documents/FrameWork.json" "$documents/ClarityTiming.json" "$LOGS/"
        python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["tasks"])' "$LOGS/ClarityTiming.json"
        cp "$documents/Performance.json" "$LOGS/"
        rc=0
        python3 -B "$ROOT/ci/ost_runtime.py" diagnostics --profiles "$LOGS" --simulator "$SIM_ID" || rc=1
        python3 "$ROOT/tests/regressions/ClaritySpans.py" "$LOGS/ClarityTiming.json" || rc=1
        python3 "$ROOT/ci/performance.py" "$LOGS/Performance.json" | tee "$LOGS/performance.txt" || rc=1
        # A cold, independent inventory walk must not prime the concert profile.
        rm -f "$documents/Prewarm.json" "$documents/TourReady.txt"
        seat_launch -qaTour -qaPrewarm
        deadline=$((SECONDS + 240))
        while (( SECONDS < deadline )); do
            if [[ -s "$documents/Prewarm.json" ]]; then
                cp "$documents/Prewarm.json" "$LOGS/"
                python3 "$ROOT/tests/regressions/ClaritySpans.py" "$LOGS/Prewarm.json" || rc=1
                exit "$rc"
            fi
            if [[ -s "$documents/TourReady.txt" ]]; then cat "$documents/TourReady.txt"; exit 1; fi
            sleep 1
        done
        echo "No complete 48-stop inventory" >&2
        exit 1
    fi
    if [[ -s "$documents/TourReady.txt" ]]; then cat "$documents/TourReady.txt"; exit 1; fi
    sleep 2
done
echo "No complete five-minute profile" >&2
exit 1
