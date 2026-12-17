#!/bin/bash
# Use a disposable checkout for each variant. Do not publish these study trees.
set -euo pipefail
cd "$(dirname "$0")/../../../.."
trial="${1:-}"
case "$trial" in
    A) ;;
    B|C)
        patch="docs/evidence/release/swarm/$trial.patch"
        git apply --check "$patch"
        git apply "$patch"
        if [[ "$trial" == C ]]; then
            python3 -B tools/bake.py
        fi
        ;;
    *) echo "Supply A, B or C." >&2; exit 2 ;;
esac
python3 -B tools/bake.py --check
python3 -B tools/make_project.py --check
python3 -B ci/check-package.py
python3 -B - "$trial" <<'PY'
from pathlib import Path
import sys
choice = sys.argv[1]
game = Path("app/Render/Gameplay")
art = (game/"Art.swift").read_text()
marks = (game/"RuleArt.swift").read_text()
controller = Path("app/AppDelegate.swift").read_text()
warm = (game/"Prewarm.swift").read_text()
assert "SKTexture.preload" in warm and "RiderSigns.prewarm" in warm
assert ("DecodedDeck" in art) == (choice == "B")
assert ("StudyAtlas" in art) == (choice == "C")
if choice == "B":
    assert "DecodedDeck.start" in controller and "DecodedDeck.mark" in marks
    assert "qos: .utility" in art and "source.preparingForDisplay()" in art
    assert "drawWorkerBadge(" in art and "DispatchQueue.main.async" in art
    assert "SKTexture" not in art.split("enum DecodedDeck", 1)[1]
    assert "lastFrame" in controller and "snapshotView" in controller
if choice == "C":
    assert "StudyAtlas.sprite(" in (game/"RiderSigns.swift").read_text()
    assert "StudyAtlas.crop" in marks and "SKTexture(rect:" in art
assets = [p for p in Path("app/Assets").rglob("*") if p.is_file()]
print(f"Trial {choice} source preflight PASS. Asset bytes {sum(p.stat().st_size for p in assets)}.")
PY
