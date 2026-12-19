# Sourced by Run_Seat_Swarm.sh and mac-qa.sh. No global developer path changes.
BUNDLE_ID=ai.foxforgestudio.SeatSwarmPrototype
BUILD_DIR="$ROOT/.ios-build"
DERIVED="$BUILD_DIR/DerivedData"

# QA logs go to fd 3 so that probes and captured IDs remain machine-readable.
seat_limit() {
    local deadline="$1"
    shift
    if [[ "${SEAT_QA_LIMITS:-}" == 1 ]]; then
        printf '[%s] %s (%ss)\n' "$(date -u +%T)" "$*" "$deadline" >&3
        python3 "$ROOT/ci/timed.py" "$deadline" "$@"
    else
        "$@"
    fi
}

# Probe the tools used by the build. Their locations inside Xcode may vary.
# A failed probe only changes this launcher's process environment.
seat_probe_xcode() {
    local candidate="${1%/}" version simtool
    case "$candidate" in
        *.app) candidate="$candidate/Contents/Developer" ;;
    esac
    if [[ -n "$candidate" ]]; then
        export DEVELOPER_DIR="$candidate"
    else
        unset DEVELOPER_DIR
    fi
    if ! version="$(seat_limit 15 xcrun xcodebuild -version 2>&1)" || [[ "$version" != *"Xcode "* ]]; then
        if [[ -z "$build_error" || "$candidate" == *.app/Contents/Developer ]]; then
            build_error="${candidate:-System selection} — $version"
        fi
        return 1
    fi
    if ! simtool="$(seat_limit 15 xcrun --find simctl 2>&1)" || [[ -z "$simtool" ]]; then
        sim_error="${candidate:-System selection} — $simtool"
        return 1
    fi
    printf '%s\n' "$version"
    printf 'Developer tools: %s\n' "${candidate:-system selection}"
    return 0
}

seat_select_xcode() {
    local requested="${DEVELOPER_DIR:-}" selected candidate build_error="" sim_error=""
    if ! command -v xcrun >/dev/null 2>&1; then
        echo "macOS cannot find xcrun. Check that /usr/bin is on PATH and finish Xcode setup." >&2
        return 1
    fi
    if [[ -n "$requested" ]] && seat_probe_xcode "$requested"; then return 0; fi
    # A stale DEVELOPER_DIR can also affect xcode-select itself.
    unset DEVELOPER_DIR
    selected="$(seat_limit 8 xcode-select -p 2>/dev/null || true)"
    if seat_probe_xcode ""; then return 0; fi
    if [[ -n "$selected" && "$selected" != "$requested" ]] && seat_probe_xcode "$selected"; then return 0; fi
    for candidate in /Applications/Xcode.app /Applications/Xcode*.app "$HOME"/Applications/Xcode*.app; do
        if [[ -d "$candidate" ]] && seat_probe_xcode "$candidate"; then return 0; fi
    done
    # Discover renamed bundles and installations outside /Applications.
    unset DEVELOPER_DIR
    candidate="$(seat_limit 8 osascript -e 'POSIX path of (path to application id "com.apple.dt.Xcode")' 2>/dev/null || true)"
    if [[ "$candidate" == /*.app || "$candidate" == /*.app/ ]] && seat_probe_xcode "$candidate"; then return 0; fi
    unset DEVELOPER_DIR
    while IFS= read -r candidate; do
        if [[ "$candidate" == /*.app ]] && seat_probe_xcode "$candidate"; then return 0; fi
    done < <(seat_limit 10 mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'" 2>/dev/null || true)
    if [[ -n "$sim_error" ]]; then
        printf 'Xcode responded, but simctl is unavailable. Open Xcode to complete component installation.\n%s\n' "$sim_error" >&2
    else
        printf 'Could not run xcodebuild from a full Xcode installation. Open Xcode once and finish setup.\n%s\n' "$build_error" >&2
    fi
    echo 'To select a specific installation for this launch, use DEVELOPER_DIR="/path/to/Xcode.app" bash Run_Seat_Swarm.sh' >&2
    return 1
}

seat_setup() {
    if [[ "$(uname -s)" != Darwin ]]; then
        echo "This launcher needs macOS with Xcode and an iOS 16+ Simulator runtime." >&2
        return 1
    fi
    seat_select_xcode || return 1
    mkdir -p "$BUILD_DIR"
    LOGS="$(mktemp -d "$BUILD_DIR/$1-$(date +%Y%m%d-%H%M%S)-XXXXXX")"
    echo "Logs in $LOGS"
    if ! seat_limit 10 python3 -V >/dev/null 2>&1; then
        echo "Python 3 is required for simulator discovery. Complete Xcode setup or install Python 3." >&2
        return 1
    fi
    # Do not nest simctl under xcrun's Python. On a cold Mac runner the
    # simulator service may need time to start before it can list devices.
    local sdk inventory
    sdk="$(seat_limit 15 xcrun --sdk iphonesimulator --show-sdk-version 2>/dev/null || true)"
    inventory="$LOGS/available.json"
    if ! seat_limit 120 xcrun simctl list devices available --json > "$inventory"; then
        echo "Retrying simulator inventory after startup." >&2
        seat_limit 90 xcrun simctl list devices available --json > "$inventory" || return 1
    fi
    SIM_ID="$(seat_limit 45 python3 "$ROOT/ci/simulator.py" "$inventory" "$sdk")" || return 1
    if ! seat_limit 300 xcrun simctl bootstatus "$SIM_ID" -b &&
       ! { [[ "${GITHUB_ACTIONS:-}" == true ]] && seat_limit 150 xcrun simctl bootstatus "$SIM_ID" -b; }; then
        echo "The selected iPhone could not boot. Check its runtime in Xcode Settings or set SIMULATOR_DEVICE to a different iPhone." >&2
        return 1
    fi
    # simctl and screenshots work without a foreground Simulator window.
    if [[ "${GITHUB_ACTIONS:-}" == true ]]; then return 0; fi
    local developer
    developer="${DEVELOPER_DIR:-$(seat_limit 8 xcode-select -p 2>/dev/null || true)}"
    seat_show_device "$developer" "$SIM_ID"
}

# Run only after bootstatus has completed. Device Hub needs a device URL,
# especially when multiple simulator windows are open in different Xcodes.
seat_show_device() {
    local developer="${1%/}" udid="$2" hub
    local url="devices://device/open?id=$udid"
    if [[ "$developer" == *.app ]]; then developer="$developer/Contents/Developer"; fi
    for hub in "$developer/../Applications/DeviceHub.app" "$developer/Applications/DeviceHub.app"; do
        if [[ -d "$hub" ]]; then
            if seat_limit 12 open -a "$hub" "$url" || seat_limit 12 open "$url"; then return 0; fi
            seat_limit 12 open "$hub" || true
            echo "Select the booted iPhone in Device Hub. Its ID is $udid." >&2
            return 0
        fi
    done
    if [[ -d "$developer/Applications/Simulator.app" ]] &&
        seat_limit 12 open "$developer/Applications/Simulator.app" --args -CurrentDeviceUDID "$udid"; then return 0; fi
    if ! seat_limit 12 open "$url" && ! seat_limit 12 open -a Simulator --args -CurrentDeviceUDID "$udid"; then
        echo "The phone is running. In Xcode > Open Developer Tool choose Device Hub (Xcode 27+) or Simulator, then select $udid." >&2
    fi
}

# Bind reuse to this checkout, simulator, production inputs and actual executable.
seat_release_digest() {
    shasum -a 256 "$DERIVED/Build/Products/Release-iphonesimulator/SeatSwarm.app/SeatSwarm"
}

seat_concert_receipt() {
    cat "$LOGS/source.json"
    printf '%s\n' "$SIM_ID"
    seat_release_digest
}

seat_install() {
    local config="$1"
    shift
    if [[ ${1:-} == --profile ]]; then
        # Concert and live OST alone use incremental Swift at Release -O.
        set -- SWIFT_COMPILATION_MODE=singlefile
    fi
    if [[ $config == Release ]]; then rm -f "$DERIVED/concert.receipt"; fi
    echo "Building SeatSwarm ($config)…"
    local info="app/Info.plist"
    if [[ -n "${SEAT_CAPTURE_INFO:-}" ]]; then info="$SEAT_CAPTURE_INFO"; fi
    seat_limit 510 xcrun xcodebuild -quiet -project "$ROOT/SeatSwarm.xcodeproj" -scheme SeatSwarm \
        -configuration "$config" -destination-timeout 150 -sdk iphonesimulator -destination "platform=iOS Simulator,id=$SIM_ID" \
        -derivedDataPath "$DERIVED" "INFOPLIST_FILE=$info" "$@" build 2>&1 | tee "$LOGS/$config-build.log" || return 1
    seat_install_product "$config"
}

seat_install_product() {
    local app="$DERIVED/Build/Products/$1-iphonesimulator/SeatSwarm.app"
    if [[ ! -x "$app/SeatSwarm" ]]; then
        echo "Missing app executable at $app/SeatSwarm" >&2
        return 1
    fi
    # Preserve the app container and previous local playtest files.
    seat_limit 12 xcrun simctl terminate "$SIM_ID" "$BUNDLE_ID" >/dev/null 2>&1 || true
    if seat_limit 210 xcrun simctl install "$SIM_ID" "$app"; then
        return 0
    else
        local result="$?"
        if [[ "$result" != 124 || "${GITHUB_ACTIONS:-}" != true ]]; then return "$result"; fi
        echo "A cold simulator install exceeded its deadline. Waiting for boot and retrying once." >&2
        seat_limit 120 xcrun simctl bootstatus "$SIM_ID" -b || return 1
        seat_limit 210 xcrun simctl install "$SIM_ID" "$app"
    fi
}

seat_launch() {
    seat_limit 150 xcrun simctl launch --terminate-running-process "$SIM_ID" "$BUNDLE_ID" "$@"
}
