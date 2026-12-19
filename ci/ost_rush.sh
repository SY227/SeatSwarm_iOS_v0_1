#!/bin/bash
# D101. Reuse the Concert product or incrementally build a control in its DerivedData.
set -euo pipefail
if [[ "$(uname -s)" != Darwin ]]; then echo "SKIPPED Release simulator needs macOS"; exit 0; fi
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
mkdir -p "${1:?pass an output folder}"
out="$(cd "$1" && pwd -P)"
variant="${2:-A}"
[[ "$variant" =~ ^[ABC]$ ]]
routes=(rush)
if [[ "${3:-rush}" == all ]]; then routes=(rush bus cafe theater wedding ferry concert); fi
cd "$ROOT"
source "$ROOT/ci/xcode-common.sh"
SEAT_QA_LIMITS=1
exec 3>&2
seat_setup soundtrack
python3 -B ci/profile_source.py "$LOGS"
reuse=0
if [[ -f "$DERIVED/concert.receipt" ]] &&
   seat_concert_receipt | cmp -s - "$DERIVED/concert.receipt"; then
    reuse=1
    concert="$(seat_release_digest)"
elif [[ ${4:-} == --after-concert ]]; then
    echo "FAIL INV-204 · missing or stale Concert build for $variant" >&2
    exit 1
fi

player=app/Audio/BusAudio.swift
if [[ $variant != A ]]; then
    # Retain the same paths, build database and Swift dependencies as Concert.
    # Restore before grading so profile_source still describes production inputs.
    change="docs/evidence/ost-v2-install/swarm/$variant.patch"
    git apply --include="$player" "$change"
    trap 'git apply --reverse --include="$player" "$change"' EXIT
    trap 'exit 1' HUP INT TERM
fi
digest="$(shasum -a 256 "$player" | cut -d' ' -f1)"
if [[ $variant == A && $reuse == 1 ]]; then
    echo "INV-204 · installing the existing Concert Release product"
    seat_install_product Release
else
    seat_install Release --profile
fi
if [[ $variant != A ]]; then
    git apply --reverse --include="$player" "$change"
    trap - EXIT HUP INT TERM
    if [[ $reuse == 1 && "$(seat_release_digest)" == "${concert:-}" ]]; then
        echo "FAIL INV-204 · $variant did not replace the Concert binary" >&2
        exit 1
    fi
fi
documents="$(seat_limit 60 xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)/Documents"
mkdir -p "$documents"
failed=0
for name in "${routes[@]}"; do
    echo "Release OST · $variant · $name"
    folder="$out/$name"
    mkdir -p "$folder"
    rm -f "$documents"/{Profile,ClarityTiming,FrameWork}.json "$documents/TourReady.txt"
    python3 -B "$ROOT/ci/profile_source.py" "$folder"
    python3 -B - "$folder" "$variant" "$digest" <<'PY'
from pathlib import Path
import json, sys
stamp = Path(sys.argv[1]) / 'source.json'
stamp.write_text(json.dumps(dict(json.loads(stamp.read_bytes()), variant=sys.argv[2],
    player=sys.argv[3]),sort_keys=True)+'\n')
PY
    seat_launch -qaTour -qaClarity -qaOST "$name" | tee "$folder/launch.log"
    deadline=$((SECONDS + 120))
    while [[ ! -s "$documents/Profile.json" ]]; do
        if [[ -s "$documents/TourReady.txt" ]]; then cat "$documents/TourReady.txt"; exit 1; fi
        if (( SECONDS >= deadline )); then echo "Missing $name timing export"; exit 1; fi
        sleep 0.3
    done
    cp "$documents"/{Profile,ClarityTiming,FrameWork}.json "$folder/"
    python3 -B "$ROOT/ci/ost_runtime.py" diagnostics --profiles "$folder" --simulator "$SIM_ID"
    seat_limit 30 xcrun simctl terminate "$SIM_ID" "$BUNDLE_ID"
    if python3 -B "$ROOT/ci/ost_runtime.py" profile --profiles "$folder" --variant "$variant" | tee "$folder/review.log"; then
        continue
    else
        codes=("${PIPESTATUS[@]}")
        if [[ $variant != A && ${codes[0]} == 42 && ${codes[1]} == 0 ]]; then
            failed=42
        else
            exit 1
        fi
    fi
done
exit "$failed"
