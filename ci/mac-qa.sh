#!/bin/bash
# Build both configurations, run the app's replay check, and capture the scene.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$ROOT/ci/xcode-common.sh"
SEAT_QA_LIMITS=1
exec 3>&2
# Validate the project before first-boot migration competes for the runner.
seat_limit 120 python3 "$ROOT/tools/make_project.py" --check
seat_setup qa
exec 3> >(tee "$LOGS/phase.log" >&2)
seat_qa_exit() {
    local result="$?"
    if [[ "$result" != 0 ]]; then
        echo "QA failed with exit $result. Capturing device diagnostics." >&2
        seat_limit 10 xcrun simctl list devices available > "$LOGS/devices.txt" 2>&1 || true
        seat_limit 15 xcrun simctl spawn "$SIM_ID" log show --last 2m --style compact \
            --predicate 'process == "SeatSwarm"' > "$LOGS/app.log" 2>&1 || true
    fi
    return "$result"
}
trap seat_qa_exit EXIT

# simctl can return native portrait pixels for a landscape-only scene.
# Normalize only the saved PNG. The simulator and app orientation stay unchanged.
seat_capture() {
    local path="$1" size width height
    seat_limit 45 xcrun simctl io "$SIM_ID" screenshot "$path" || return 1
    size="$(seat_limit 45 sips -g pixelWidth -g pixelHeight "$path")" || return 1
    width="$(awk '$1 == "pixelWidth:" {print $2}' <<< "$size")"
    height="$(awk '$1 == "pixelHeight:" {print $2}' <<< "$size")"
    if [[ ! "$width" =~ ^[0-9]+$ || ! "$height" =~ ^[0-9]+$ || "$width" == "$height" ]]; then
        echo "Unexpected screenshot dimensions for $path" >&2
        return 1
    fi
    if (( height > width )); then
        seat_limit 45 sips -r -90 "$path" --out "$path.rotated.png" >/dev/null || return 1
        mv "$path.rotated.png" "$path" || return 1
    fi
    test -s "$path"
}

for config in Debug Release; do
    seat_install "$config"
    app="$DERIVED/Build/Products/$config-iphonesimulator/SeatSwarm.app"
    for resource in bus.json default.json ride.json ride.hashes Assets/Sound/journey.wav PrivacyInfo.xcprivacy; do
        if [[ ! -s "$app/$resource" ]]; then
            echo "Missing or empty bundled resource in $config: $resource" >&2
            exit 1
        fi
    done
    seat_limit 120 python3 "$ROOT/ci/check-package.py" --bundle "$app"
    data="$(seat_limit 60 xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)"
    marker="$data/Documents/QA.txt"
    if [[ -f "$marker" ]]; then
        mv "$marker" "$LOGS/$config-previous.txt"
    fi
    seat_launch -qaReplay | tee "$LOGS/$config-launch.log"
    echo "Waiting up to 90s for $config replay confirmation." >&3
    for ((attempt = 0; attempt < 90; attempt++)); do
        if [[ -s "$marker" ]]; then break; fi
        sleep 1
    done
    if [[ ! -s "$marker" ]] || ! grep -q '^SEAT_QA_PASS' "$marker"; then
        echo "Replay check failed or timed out in $config." >&2
        if [[ -s "$marker" ]]; then cat "$marker" >&2; fi
        seat_capture "$LOGS/$config-failure.png" || true
        exit 1
    fi
    cat "$marker" >&3; echo >&3
    cp "$marker" "$LOGS/$config-replay.txt"
    sleep 2
    seat_capture "$LOGS/$config-gameplay.png"
    echo "$config replay passed."
done
echo "Inspect both gameplay screenshots in $LOGS"
