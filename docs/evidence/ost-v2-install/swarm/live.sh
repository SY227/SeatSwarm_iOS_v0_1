#!/bin/bash
# Run outside the viewport clone. Each profile builder makes a disposable app copy.
set -euo pipefail
if [[ $(uname -s) != Darwin ]]; then
    echo "SKIPPED simulator audio trials require macOS"
    exit 0
fi
mkdir -p "${1:?pass an output directory}"
out="$(cd "$1" && pwd -P)"
cd "$(dirname "$0")/../../../.."
failed=0
# Leave the simulator on A even after a control exceeds a numeric budget.
for preset in B C A; do
    echo "OST live comparison $preset"
    if bash ci/ost_rush.sh "$out/$preset" "$preset" all 2>&1 | tee "$out/$preset.log"; then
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
python3 -B - "$out" <<'PY' | tee "$out/summary.log"
import hashlib
import json
import math
from pathlib import Path
import sys

root = Path(sys.argv[1])
seen = set()
for preset in "ABC":
    print((root/(preset+".result")).read_text().strip())
print("preset route samples p99_ms max_ms dropped calm ripple finale ducked restored unsafe")
for preset in "ABC":
    for route in "bus cafe theater wedding ferry concert rush".split():
        raw = (root/preset/route/"ClarityTiming.json").read_bytes()
        key = hashlib.sha256(raw).digest()
        if key in seen:
            raise ValueError("Repeated live trace " + preset + "/" + route)
        seen.add(key)
        data = json.loads(raw)
        samples = sorted(data["audioWait"])
        counts = data["counters"]
        p99 = samples[math.ceil(len(samples)*0.99)-1]
        print(preset, route, len(samples), round(p99, 3), round(max(samples), 3),
              counts["staleCues"], counts["mixCalm"], counts["mixRipple"],
              counts["mixFinale"], counts["mixDucked"], counts["duckRelease"],
              counts.get("mixUnsafe", 0))
PY
exit "$failed"
