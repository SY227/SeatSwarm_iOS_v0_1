#!/bin/bash
# Build both configurations, run the app's replay check, and capture the full tour.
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
    local -a transform
    transform=()
    if (( height > width )); then transform=(-r -90); fi
    if [[ "${GITHUB_ACTIONS:-}" == true ]]; then
        # Store a compact review gallery on CI, keeping local captures at native resolution.
        local jpeg="${path%.png}.jpg"
        transform+=(-s format jpeg -s formatOptions 92 -Z 1800)
        seat_limit 60 sips "${transform[@]}" "$path" --out "$jpeg" >/dev/null || return 1
        test -s "$jpeg" || return 1
        rm -f "$path"
    elif (( height > width )); then
        seat_limit 45 sips "${transform[@]}" "$path" --out "$path.rotated.png" >/dev/null || return 1
        mv "$path.rotated.png" "$path" || return 1
        test -s "$path"
    fi
}

# Simulator writes the scene name after presenting it. Do not advance the
# production scene until the host has captured the corresponding frame.
seat_wait_ready() {
    local expected="$1" ready="" replay="" deadline=$((SECONDS + 180))
    printf '[%s] Waiting for %s %s\n' "$(date -u +%T)" "$config" "$expected" >&3
    while (( SECONDS < deadline )); do
        ready=""; replay=""
        if [[ -s "$documents/TourReady.txt" ]]; then ready="$(<"$documents/TourReady.txt")" || ready=""; fi
        if [[ -s "$documents/QA.txt" ]]; then replay="$(<"$documents/QA.txt")" || replay=""; fi
        if [[ "$ready" == *FAIL* || "$replay" == *FAIL* ]]; then
            printf 'QA failure during %s %s. Ready [%s] replay [%s]\n' "$config" "$expected" "$ready" "$replay" >&2
            return 1
        fi
        if [[ "$expected" == replay ]]; then
            if [[ "$replay" == SEAT_QA_PASS* && -s "$documents/TourProfile.txt" ]]; then return 0; fi
        elif [[ "$ready" == "$expected" ]]; then
            return 0
        fi
        sleep 0.5
    done
    printf 'Timeout during %s %s. Ready [%s] replay [%s]\n' "$config" "$expected" "$ready" "$replay" >&2
    seat_capture "$LOGS/$config-failure.png" || true
    return 1
}

screens=(opening menu map settings bus cafe theater wedding ferry concert busZ1 busZ2 cafeZ1 cafeZ2 theaterZ1 theaterZ2 weddingZ1 weddingZ2 ferryZ1 ferryZ2 concertZ1 concertZ2 pause result transition lanternNight quietRideHome)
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
    documents="$data/Documents"
    test -d "$data"
    for marker in QA TourReady TourAck TourProfile; do
        rm -f "$documents/$marker.txt"
    done
    seat_launch -qaReplay -qaTour | tee "$LOGS/$config-launch.log"
    for name in "${screens[@]}"; do
        seat_wait_ready "$name"
        seat_capture "$LOGS/$config-$name.png"
        case "$name" in
            bus|cafe|theater|wedding|ferry|concert)
                seat_limit 30 python3 "$ROOT/ci/check-capture.py" "$LOGS/$config-$name".*
                ;;
        esac
        printf '%s\n' "$name" > "$documents/.TourAck-$$"
        mv -f "$documents/.TourAck-$$" "$documents/TourAck.txt"
    done
    seat_wait_ready done
    seat_wait_ready replay
    cp "$documents/QA.txt" "$LOGS/$config-replay.txt"
    cp "$documents/TourProfile.txt" "$LOGS/$config-TourProfile.txt"
    cat "$LOGS/$config-replay.txt" >&3; echo >&3
    echo "$config replay passed. Captured ${#screens[@]} screens."
done
echo "Inspect both tour galleries in $LOGS"
