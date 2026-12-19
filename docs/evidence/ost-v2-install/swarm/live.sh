#!/bin/bash
# Numbered RG-4 trials must reuse the Concert build on that runner.
set -euo pipefail
if [[ $(uname -s) != Darwin ]]; then
    echo "SKIPPED simulator audio trials require macOS"
    exit 0
fi
mkdir -p "${1:?pass an output directory}"
out="$(cd "$1" && pwd -P)"
cd "$(dirname "$0")/../../../.."
failed=0
mode=--after-concert
# Leave the simulator on A even after a control exceeds a numeric budget.
case "${2:-all}" in
    1) presets=(A) ;;
    2) presets=(B) ;;
    3) presets=(C) ;;
    all) presets=(B C A); mode=--standalone ;;
    *) echo "Expected trial number 1, 2 or 3" >&2; exit 2 ;;
esac
for preset in "${presets[@]}"; do
    echo "OST live comparison $preset"
    if bash ci/ost_rush.sh "$out/$preset" "$preset" all "$mode" 2>&1 | tee "$out/$preset.log"; then
        status=PASS
    else
        codes=("${PIPESTATUS[@]}")
        if [[ $preset != A && ${codes[0]} == 42 && ${codes[1]} == 0 ]]; then
            status=REJECTED
        else
            status=FAIL
            failed=1
        fi
    fi
    echo "$status live comparison $preset" | tee "$out/$preset.result"
done
if [[ "${2:-all}" == all ]]; then
    python3 -B docs/evidence/ost-v2-install/swarm/summary.py "$out" | tee "$out/summary.log"
fi
exit "$failed"
