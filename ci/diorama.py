#!/usr/bin/env python3
"""Deterministic Z0 layout mirror, with native checks in Cabin.verifyGeometry."""
import json
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "app/Render/Gameplay"
ARCHIVE = sorted((ROOT / "content/stages").rglob("*.json"))
assert len(ARCHIVE) == 48
camera = (GAME / "DioramaCamera.swift").read_text()
cabin = (GAME / "Cabin.swift").read_text()
world = (GAME / "VenueLayers.swift").read_text()
art = (GAME / "Cutaway.swift").read_text()
for fragment in ("0.50", "0.66", "0.61", "1.55", "1.3", "1.8", "0.65",
                 "SKCameraNode()", "safeAreaInsets", "duration: reduced ? 0 : 0.18"):
    assert fragment in camera, fragment
for fragment in ("1490 / CGFloat", "ideal * 0.7", "? 452 : 150", "spacing / 285",
                 "point.adding(0, 78)", "width: 288 * scale, height: 282",
                 "64 / unit", "0.75 * min(315", "236, p.fullHeight", "0.963"):
    assert fragment in cabin, fragment
for fragment in ("262 * scale", "y: 0.212", "ride * 154", "ride * 52", "front.alpha = opacity"):
    assert fragment in world, fragment
assert '2532 / Art.size.width' in art
# On device, extensionless keys in the runtime SKTextureAtlas dictionary
# resolved to Apple's red cross. Check every production page and direct load.
assert 'SKTextureAtlas(dictionary:' not in art and 'SKTexture(image: image)' in art
for key in ('shellBack', 'shellFront', 'seat', 'bench', 'mouse', 'pavement'):
    assert f'"{key}": render(' in art and f'"{key}"' in world
assert "0.18 - min(1" in camera and "0.55)) * 0.1" in camera
assert "UIImage(contentsOfFile:" not in (GAME / "Art.swift").read_text()
assert "root.sprite(" not in cabin.split("func burst(", 1)[1].split("func draw(", 1)[0]
assert "bus.advance(" not in camera and "SeatCore" not in camera
bindings = (GAME / "ScenicArt.swift").read_text().split("static func binding", 1)[1].split("static let", 1)[0]
for cue in "landmark tunnel glare band construction horn bakery fishmarket flowers".split():
    assert f"case .{cue}:" in bindings, cue

# Landscape reference profiles, dimensions and insets in points.
devices = {
    "SE": (667, 375, 0, 0, 0, 0, 0.66),
    "12": (844, 390, 47, 47, 0, 21, 0.61),
    "Max": (956, 440, 62, 62, 0, 21, 0.61),
    "iPad": (1024, 768, 0, 0, 24, 20, 0.50),
}


def projection(seats):
    feet = []
    for seat in seats:
        count = sum(p["row"] == seat["row"] for p in seats)
        ideal = 924.5 + (seat["column"] - (count - 1) / 2) * 1490 / max(1, count - 1)
        ref = 452 if seat["row"] == 0 else 150
        feet.append((ideal * .7 + seat["x"] * .3, ref + (851 - seat["y"] - ref) * .16))
    result = []
    for index, (x, y) in enumerate(feet):
        gap = min(math.dist((x, y), other) for j, other in enumerate(feet) if j != index)
        result.append((x, y + 78, min(1, gap / 285)))
    return result


def hit(centers, px, py, unit):
    best = math.inf
    candidate = None
    minimum = 32 / unit
    for i, (x, y, scale) in enumerate(centers):
        dx, dy = abs(x - px), abs(y - py)
        d = dx * dx + dy * dy
        if d >= best:
            continue
        w, h = max(144 * scale, minimum), max(141, minimum)
        if (dx <= w and dy <= h) or d <= (.75 * min(315, 288 * scale)) ** 2:
            candidate, best = i, d
    return candidate


def measure():
    total = 0
    correct = 0
    worst = 1
    smallest = math.inf
    for path in ARCHIVE:
        data = json.loads(path.read_text())
        centers = projection(data["graph"]["seats"])
        for device, (w, h, left, right, top, bottom, share) in devices.items():
            width, height = w - left - right, h - top - bottom
            unit = min(width * share / 1849, height * .79 / 851)
            assert abs(1849 * unit / width - share) < 1E-6, device
            offset = min(height * .058, max(0, (height - unit * 851) / 2))
            min_height = unit * 236 * .963 * .984
            assert min_height >= 44, (device, min_height)
            smallest = min(smallest, min_height)
            for x, y, scale in centers:
                cx = (x - 924.5) * unit + width / 2
                cy = (y - 425.5) * unit + height / 2 - offset
                half_width, half_height = max(32, 144 * unit * scale), max(32, 141 * unit)
                assert half_width <= cx <= width - half_width, (device, path, cx)
                assert half_height <= cy <= height - half_height, (device, path, cy)
                assert cy + (274 * 1.035 - 78) * unit <= height, (device, path, cy)
            if device != "SE":
                continue
            rng = random.Random(227 + data["id"])
            passed = 0
            # Sample the entire bounding box of each upholstered seat pad,
            # including rounded corners. Feet sit 21.2% up the 223-unit sprite.
            for n in range(10_000):
                index = n % len(centers)
                x, y, scale = centers[index]
                px = x + rng.uniform(-131, 131) * scale
                py = y - 78 + rng.uniform(-47.276, 41) * scale
                passed += hit(centers, px, py, unit) == index
            correct += passed
            total += 10_000
            worst = min(worst, passed / 10_000)
            assert passed >= 9950, (path.name, passed)
    print(f"SE painted-pad hit model {correct:,}/{total:,}, worst stage {worst:.2%}.")
    print(f"Four safe-area models × {len(ARCHIVE)} stages. Minimum nominal rider {smallest:.2f} pt.")
    print("Shell overlay upper bound 0.18 at full overlap, 0.08 at Z1.")
    print("No simulation clock writes. Nine exhaustive art bindings. Pooled bursts.")
    print("Models only. Native transforms are checked separately in the simulator tour.")


if __name__ == "__main__":
    measure()
