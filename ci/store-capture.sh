#!/bin/bash
# Capture real simulator pixels in an isolated gallery. The movie has no microphone or music track.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
source "$ROOT/ci/xcode-common.sh"
SEAT_QA_LIMITS=1
exec 3>&2
seat_setup showcase
# A headless iPad starts upright and has no operator to rotate it. Pin only
# the temporary showcase product. The app and standard QA use app/Info.plist.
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
seat_install Release
data="$(seat_limit 60 xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)"
documents="$data/Documents"
mkdir -p "$documents" "$LOGS/stills"
rm -f "$documents/TourReady.txt" "$documents/TourAck.txt"
seat_launch -qaTour -qaShowcase
wait_marker() {
    local deadline=$((SECONDS+180)) token
    while (( SECONDS < deadline )); do
        token=""
        if [[ -s "$documents/TourReady.txt" ]]; then token="$(<"$documents/TourReady.txt")"; fi
        if [[ "$token" == "$1" ]]; then return 0; fi
        if [[ "$token" == FAIL* ]]; then echo "$token" >&2; return 1; fi
        sleep 0.1
    done
    echo "Timed out waiting for $1, current marker $token" >&2
    seat_limit 30 xcrun simctl io "$SIM_ID" screenshot "$LOGS/timeout.png" || true
    return 1
}
wait_marker wide
sleep 0.5
movie="$LOGS/DioramaDrive.mov"
xcrun simctl io "$SIM_ID" recordVideo --codec=h264 "$movie" >"$LOGS/record.log" 2>&1 &
recorder="$!"
end_recording() {
    if [[ -n "${recorder:-}" ]]; then
        kill -INT "$recorder" 2>/dev/null || true
        for ((attempt=0;attempt<100;attempt++)); do
            kill -0 "$recorder" 2>/dev/null || break
            sleep 0.1
        done
        kill -TERM "$recorder" 2>/dev/null || true
        wait "$recorder" || true
        recorder=""
    fi
}
trap end_recording EXIT
sleep 1
kill -0 "$recorder"
printf 'roll\n' > "$documents/TourAck.txt"
wait_marker done
end_recording
test -s "$movie"
# The seven stops use full resolution. Complete handshakes for the other frames.
rm -f "$documents/TourReady.txt" "$documents/TourAck.txt"
seat_launch -qaTour
for shot in opening menu map settings bus cafe theater wedding ferry concert busZ1 busZ2 cafeZ1 cafeZ2 theaterZ1 theaterZ2 weddingZ1 weddingZ2 ferryZ1 ferryZ2 concertZ1 concertZ2 pause result transition lanternNight quietRideHome rush remix postcard guideStill guideDrag guideLanded arriving viewLandmark wrongSide viewSunlight viewWater happy resetConfirm freshMenu; do
    wait_marker "$shot"
    case "$shot" in
        bus|cafe|theater|wedding|ferry|concert|lanternNight|map)
            file="$LOGS/stills/$shot.png"
            seat_limit 40 xcrun simctl io "$SIM_ID" screenshot --mask=ignored "$file"
            w="$(sips -g pixelWidth "$file" | awk '/pixelWidth:/ {print $2}')"
            h="$(sips -g pixelHeight "$file" | awk '/pixelHeight:/ {print $2}')"
            if (( h > w )); then sips -r -90 "$file" >/dev/null; fi
            sips -g pixelWidth -g pixelHeight "$file" | tee -a "$LOGS/dimensions.txt"
            ;;
    esac
    printf '%s\n' "$shot" > "$documents/TourAck.txt"
done
wait_marker done
echo "Captured eight native stills and a gameplay movie under $LOGS"
