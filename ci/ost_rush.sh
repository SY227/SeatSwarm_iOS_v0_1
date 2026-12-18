#!/bin/bash
# Runs from an unmodified source checkout. Each trial has its own temporary Release product.
set -euo pipefail
if [[ "$(uname -s)" != Darwin ]]; then echo "SKIPPED Release simulator needs macOS"; exit 0; fi
src="$(cd "$(dirname "$0")/.." && pwd -P)"
mkdir -p "${1:?pass an output folder}"
out="$(cd "$1" && pwd -P)"
variant="${2:-A}"
[[ "$variant" =~ ^[ABC]$ ]]
routes=(rush)
if [[ "${3:-rush}" == all ]]; then routes=(rush bus cafe theater wedding ferry concert); fi
# Collect only the six absent A traces. Do not rerun or replace Rush.
if [[ ${3:-} == venues ]]; then
    [[ $variant == A ]]
    routes=(bus cafe theater wedding ferry concert)
fi
ROOT="$(mktemp -d "${TMPDIR:-/tmp}/ost-audit.XXXXXXXX")"
trap 'rm -rf "$ROOT"' EXIT
cd "$src"
rsync -a --exclude='xcuserdata' --exclude='__pycache__' app core stageio flow content tuning config \
    ci replays SeatSwarmStoreTests SeatSwarm.xcodeproj "$ROOT/"
cd "$ROOT"
if [[ $variant != A ]]; then
    git apply --include=app/Audio/BusAudio.swift "$src/docs/evidence/ost-v2-install/swarm/$variant.patch"
fi
# Keep the test-only access to private commuter state local to this copy.
python3 -B - <<'PY'
from pathlib import Path
controller = Path('app/RideController.swift')
controller.write_text(controller.read_text() + '\n' + Path('ci/OSTRush.swift').read_text())
tour = Path('app/Debug/Tour.swift')
marker = '            if ProcessInfo.processInfo.arguments.contains("-qaPerformance") {'
s = tour.read_text()
if s.count(marker) != 1:
    raise ValueError('Tour entry changed')
tour.write_text(s.replace(marker, '''            #if targetEnvironment(simulator)
            if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "-qaOST") {
                profileSoundtrack(ProcessInfo.processInfo.arguments[index + 1], at: documents)
                return
            }
            #endif
''' + marker))
PY
source "$ROOT/ci/xcode-common.sh"
SEAT_QA_LIMITS=1
exec 3>&2
seat_setup soundtrack
seat_install Release
documents="$(seat_limit 60 xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)/Documents"
mkdir -p "$documents"
failed=0
for name in "${routes[@]}"; do
    echo "Release OST · $variant · $name"
    folder="$out/$name"
    mkdir -p "$folder"
    rm -f "$documents"/{Profile,ClarityTiming,FrameWork}.json "$documents/TourReady.txt"
    python3 -B "$src/ci/profile_source.py" "$folder"
    python3 -B - "$folder" "$variant" <<'PY'
from pathlib import Path
import hashlib, json, sys
stamp = Path(sys.argv[1]) / 'source.json'
stamp.write_text(json.dumps(dict(json.loads(stamp.read_bytes()), variant=sys.argv[2],
    player=hashlib.sha256(Path('app/Audio/BusAudio.swift').read_bytes()).hexdigest()),sort_keys=True)+'\n')
PY
    seat_launch -qaTour -qaClarity -qaOST "$name" | tee "$folder/launch.log"
    deadline=$((SECONDS + 120))
    while [[ ! -s "$documents/Profile.json" ]]; do
        if [[ -s "$documents/TourReady.txt" ]]; then cat "$documents/TourReady.txt"; exit 1; fi
        if (( SECONDS >= deadline )); then echo "Missing $name timing export"; exit 1; fi
        sleep 0.3
    done
    cp "$documents"/{Profile,ClarityTiming,FrameWork}.json "$folder/"
    python3 -B "$src/ci/ost_runtime.py" diagnostics --profiles "$folder" --simulator "$SIM_ID"
    seat_limit 30 xcrun simctl terminate "$SIM_ID" "$BUNDLE_ID"
    if python3 -B "$src/ci/ost_runtime.py" profile --profiles "$folder" --variant "$variant" | tee "$folder/review.log"; then
        continue
    else
        codes=("${PIPESTATUS[@]}")
        if [[ $variant != A && ${codes[0]} == 42 && ${codes[1]} == 0 ]]; then
            failed=42
        elif [[ ${3:-} == venues && ${codes[0]} == 1 && ${codes[1]} == 0 ]]; then
            # Retain the nonzero exit while allowing the remaining routes to export.
            failed=1
        else
            exit 1
        fi
    fi
done
exit "$failed"
