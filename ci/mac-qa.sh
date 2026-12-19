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

# A fresh headless iPad can stay in portrait until physically rotated.
# Pin only this simulator test product. Production remains resizable.
if [[ "${SIMULATOR_DEVICE:-}" == iPad* ]]; then
    SEAT_CAPTURE_INFO="$LOGS/Capture.plist"
    python3 - "$ROOT/app/Info.plist" "$SEAT_CAPTURE_INFO" <<'PYTHON'
import plistlib
import sys
from pathlib import Path
info = plistlib.loads(Path(sys.argv[1]).read_bytes())
info["UISupportedInterfaceOrientations~ipad"] = info["UISupportedInterfaceOrientations"]
info["UIRequiresFullScreen"] = True
info["UIInterfaceOrientation~ipad"] = "UIInterfaceOrientationLandscapeRight"
Path(sys.argv[2]).write_bytes(plistlib.dumps(info))
PYTHON
fi

# simctl can return native portrait pixels for a landscape-only scene.
# Normalize only the saved PNG. The simulator and app orientation stay unchanged.
seat_capture() {
    local path="$1" size width height
    seat_limit 120 xcrun simctl io "$SIM_ID" screenshot "$path" || return 1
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
        if [[ "$expected" == entry ]]; then sleep 0.05; else sleep 0.5; fi
    done
    printf 'Timeout during %s %s. Ready [%s] replay [%s]\n' "$config" "$expected" "$ready" "$replay" >&2
    seat_capture "$LOGS/$config-failure.png" || true
    return 1
}

# A separate isolated launch samples 18 entries, 18 input releases, 18 drags
# and 18 all-happy states. The active release is measured in monotonic time.
seat_frames() {
    local profile="$1" name
    shift
    rm -f "$documents/TourReady.txt" "$documents/TourAck.txt" "$documents/TourFrames.json"
    seat_launch -qaTour -qaFrames "$@" | tee "$LOGS/$profile-launch.log"
    if [[ "$profile" != SE ]]; then
        for name in entry drag; do
            seat_wait_ready "$name"
            seat_capture "$LOGS/$profile-$name.png"
            printf '%s\n' "$name" > "$documents/.TourAck-$$"
            mv -f "$documents/.TourAck-$$" "$documents/TourAck.txt"
        done
    fi
    seat_wait_ready done
    cp "$documents/Navigation.txt" "$LOGS/$profile-navigation.txt"
    cp "$documents/ReadNote.txt" "$LOGS/$profile-tap.txt"
    cp "$documents/TourFrames.json" "$LOGS/$profile.json"
}

# Use one clean app launch per observation. Collect all twenty even when
# one fails. Only a full table with both landing values can pass.
replay_failed=0
seat_replay_series() {
    local attempt deadline golden landing
    mkdir -p "$LOGS/replays"
    for attempt in {1..20}; do
        rm -f "$documents/Study.txt" "$documents/QA.txt"
        seat_launch -qaTour -qaStudy R > "$LOGS/replays/$config-$attempt-launch.log"
        deadline=$((SECONDS + 60))
        until [[ -s "$documents/Study.txt" && -s "$documents/QA.txt" ]] || (( SECONDS >= deadline )); do
            sleep 0.2
        done
        golden="$(cat "$documents/QA.txt" 2>/dev/null || echo MISSING)"
        landing="$(cat "$documents/Study.txt" 2>/dev/null || echo MISSING)"
        printf '%s\t%s\t%s\t%s\n' "$config" "$attempt" "$golden" "$landing" | tee -a "$LOGS/replays.tsv"
        if [[ "$golden" != SEAT_QA_PASS* || "$landing" != PASS* ]]; then replay_failed=1; fi
    done
}

screens=(opening menu map settings bus cafe theater wedding ferry concert busZ1 busZ2 cafeZ1 cafeZ2 theaterZ1 theaterZ2 weddingZ1 weddingZ2 ferryZ1 ferryZ2 concertZ1 concertZ2 pause result transition lanternNight quietRideHome rush remix postcard guideStill guideDrag guideLanded arriving viewLandmark wrongSide viewSunlight viewWater happy resetConfirm freshMenu)
for config in Release Debug; do
    if [[ "$config" == Release && "${SEAT_FRAMES_ONLY:-}" == 1 ]]; then continue; fi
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
    if [[ "${SEAT_FRAMES_ONLY:-}" == 1 ]]; then
        if [[ "${SIMULATOR_DEVICE:-}" == iPad* ]]; then
            seat_frames iPad -qaShots
        else
            seat_frames iPhone -qaShots
            seat_frames SE -qaSE
        fi
        continue
    fi
    if [[ "${SEAT_REPLAY_SERIES:-}" == 1 ]]; then
        seat_replay_series
        if [[ "${SEAT_REPLAY_ONLY:-}" == 1 ]]; then continue; fi
    fi
    rm -f "$documents/TourLayout.json" "$documents"/Palette-*.png
    seat_launch -qaReplay -qaTour | tee "$LOGS/$config-launch.log"
    for name in "${screens[@]}"; do
        seat_wait_ready "$name"
        seat_capture "$LOGS/$config-$name.png"
        case "$name" in
            bus|cafe|theater|wedding|ferry|concert|rush|remix|postcard|guideStill|guideDrag|guideLanded|arriving|viewLandmark|wrongSide|viewSunlight|viewWater|happy|resetConfirm|freshMenu)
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
    cp "$documents/TourLayout.json" "$LOGS/$config-layout.json"
    mkdir -p "$LOGS/$config-palette"
    cp "$documents"/Palette-*.png "$LOGS/$config-palette/"
    cat "$LOGS/$config-replay.txt" >&3; echo >&3
    echo "$config replay passed. Captured ${#screens[@]} screens."
    if [[ "$config" == Release && "${GITHUB_ACTIONS:-}" == true ]]; then
        python3 "$ROOT/ci/evidence.py" --record --commit "$GITHUB_SHA" --gallery "$LOGS"
    fi
    if [[ "$config" == Debug ]]; then
        if [[ "${SIMULATOR_DEVICE:-}" == iPad* ]]; then
            seat_frames iPad -qaShots
        else
            seat_frames iPhone -qaShots
            seat_frames SE -qaSE
        fi
    fi
done
if [[ "${SEAT_REPLAY_SERIES:-}" == 1 ]]; then
    python3 -B "$ROOT/ci/replays.py" "$LOGS/replays.tsv"
    if [[ "$replay_failed" != 0 ]]; then exit 1; fi
    if [[ "${SEAT_REPLAY_ONLY:-}" == 1 ]]; then exit 0; fi
fi
if [[ "${SIMULATOR_DEVICE:-}" == iPad* ]]; then
    seat_limit 30 python3 "$ROOT/ci/frames.py" "$LOGS/iPad.json"
else
    seat_limit 30 python3 "$ROOT/ci/frames.py" "$LOGS/iPhone.json" "$LOGS/SE.json"
fi
if [[ "${SEAT_FRAMES_ONLY:-}" != 1 ]]; then
    for config in Debug Release; do
        seat_limit 60 python3 "$ROOT/ci/islands.py" "$LOGS/$config-palette"
        seat_limit 120 python3 "$ROOT/ci/calm.py" "$LOGS/$config-layout.json" "$LOGS/$config-palette" | tee "$LOGS/$config-calm.txt"
    done
fi
echo "Inspect the captures and frame tables in $LOGS"
