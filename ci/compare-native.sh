#!/bin/bash
# Isolated GitHub Actions checkout only. No pushes or changes to shared refs.
set -euo pipefail
ROOT="${STUDY_ROOT:-$(cd "$(dirname "$0")/.." && pwd -P)}"
cd "$ROOT"
[[ "${GITHUB_ACTIONS:-}" == true && "$1" =~ ^[ABC]$ ]] || exit 2
source "$ROOT/ci/xcode-common.sh"
exec 3>&2
SEAT_QA_LIMITS=1
seat_setup comparison
initial="$(git rev-parse HEAD)"
test -z "$(git status --porcelain)"
git config user.name "Seat Swarm CI"
git config user.email "ci@localhost"
variant="$1"
changes=0
for key in ${STUDY_KEYS:-F G H I J K}; do
    [[ "$key" =~ ^[FGHIJK]$ ]] || exit 9
    branch="study/S-$key-$variant"
    git switch -q -c "$branch" "$initial"
    printf 'SWIFT_ACTIVE_COMPILATION_CONDITIONS = $(inherited) SW_%s_%s\n' "$key" "$variant" > Study.xcconfig
    git add Study.xcconfig
    git commit -qm "Build S-$key variant $variant"
    commit="$(git rev-parse HEAD)"
    dir="$LOGS/$key-$variant"
    mkdir -p "$dir"
    git format-patch -1 --stdout > "$dir/branch.patch"
    isolated="$DERIVED-$key-$variant"
    if seat_limit 540 xcrun xcodebuild -quiet -project "$ROOT/SeatSwarm.xcodeproj" -scheme SeatSwarm \
        -configuration Release -sdk iphonesimulator -destination "platform=iOS Simulator,id=$SIM_ID" \
        -derivedDataPath "$isolated" -xcconfig "$ROOT/Study.xcconfig" -destination-timeout 130 \
        "SWIFT_ACTIVE_COMPILATION_CONDITIONS=SW_${key}_${variant}" SWIFT_COMPILATION_MODE=wholemodule build 2>&1 | tee "$dir/xcode.log"; then
        app="$isolated/Build/Products/Release-iphonesimulator/SeatSwarm.app"
        seat_limit 15 xcrun simctl terminate "$SIM_ID" "$BUNDLE_ID" >/dev/null 2>&1 || true
        seat_limit 30 xcrun simctl uninstall "$SIM_ID" "$BUNDLE_ID" >/dev/null 2>&1 || true
        seat_limit 180 xcrun simctl install "$SIM_ID" "$app"
        data="$(seat_limit 45 xcrun simctl get_app_container "$SIM_ID" "$BUNDLE_ID" data)"
        rm -f "$data/Documents/Study.txt"
        seat_launch -qaTour -qaStudy "$key" | tee "$dir/launch.log"
        deadline=$((SECONDS+70))
        while [[ ! -s "$data/Documents/Study.txt" ]] && (( SECONDS < deadline )); do sleep 1; done
        if [[ -s "$data/Documents/Study.txt" ]]; then
            result="$(<"$data/Documents/Study.txt")"
        else
            result="FAIL No native receipt"
        fi
    else
        result="FAIL Build error"
    fi
    case "$key-$variant" in
        F-*|I-*|K-*) expected="S-$key=$variant" ;;
        G-*) expected="S-G $variant " ;;
        H-A) expected="S-H four " ;;
        H-B) expected="S-H six " ;;
        H-C) expected="S-H composer " ;;
        J-A) expected="story card " ;;
        J-B) expected="story vignette " ;;
        J-C) expected="story diorama " ;;
    esac
    if [[ "$result" != *"$expected"* ]]; then result="FAIL expected $expected but received $result"; fi
    git revert --no-edit "$commit"
    removal="$(git rev-parse HEAD)"
    git format-patch -1 --stdout > "$dir/removal.patch"
    git diff --exit-code "$initial" "$removal" -- Study.xcconfig
    git switch -q --detach "$initial"
    git branch -D "$branch"
    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$key" "$variant" "$initial" "$commit" "$removal" "$result" | tee -a "$LOGS/branches.tsv"
    if [[ "$result" == FAIL* ]]; then changes=1; fi
done
exit "$changes"
