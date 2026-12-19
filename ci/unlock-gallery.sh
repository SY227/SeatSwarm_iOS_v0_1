#!/bin/bash
# Reuse the exact Release binary that passed the StoreKit link check.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
cd "$ROOT"
source ci/xcode-common.sh
exec 3>&2
SEAT_QA_LIMITS=1
seat_setup gallery
app="$BUILD_DIR/UnlockDerived-Release/Build/Products/Release-iphonesimulator/SeatSwarm.app"
test -x "$app/SeatSwarm"
seat_limit 240 xcrun simctl install "$SIM_ID" "$app"
data="$(xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)"
documents="$data/Documents"
mkdir -p "$documents"
rm -f "$documents/TourReady.txt" "$documents/TourAck.txt"
seat_launch -qaTour
for name in opening menu map settings bus cafe theater wedding ferry concert busZ1 busZ2 cafeZ1 cafeZ2 theaterZ1 theaterZ2 weddingZ1 weddingZ2 ferryZ1 ferryZ2 concertZ1 concertZ2 pause result transition lanternNight quietRideHome rush remix postcard guideStill guideDrag guideLanded arriving viewLandmark wrongSide viewSunlight viewWater happy resetConfirm freshMenu; do
    limit=$((SECONDS + 240))
    until [[ -s "$documents/TourReady.txt" && "$(cat "$documents/TourReady.txt")" == "$name" ]]; do
        if (( SECONDS > limit )); then echo "Timeout awaiting $name"; exit 1; fi
        sleep 0.25
    done
    seat_limit 150 xcrun simctl io "$SIM_ID" screenshot "$LOGS/frame.png"
    echo "$name" > "$documents/.TourAck"
    mv "$documents/.TourAck" "$documents/TourAck.txt"
    w="$(sips -g pixelWidth "$LOGS/frame.png" | awk '/pixelWidth:/ {print $2}')"
    h="$(sips -g pixelHeight "$LOGS/frame.png" | awk '/pixelHeight:/ {print $2}')"
    size=1100
    case "$name" in *Z1|*Z2|pause|result) size=540;; esac
    args=(-s format jpeg -s formatOptions 78 -Z "$size")
    if (( h>w )); then args+=(-r -90); fi
    sips "${args[@]}" "$LOGS/frame.png" --out "$LOGS/Release-$name.jpg" >/dev/null
done
python3 -B ci/evidence.py --record --commit "$GITHUB_SHA" --gallery "$LOGS"
