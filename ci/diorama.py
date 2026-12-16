#!/usr/bin/env python3
"""Roof-off projection, painted pads and the camera aperture, in UIKit points."""
import json
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "app/Render/Gameplay"
ARCHIVE = sorted((ROOT / "content/stages").rglob("*.json"))
assert len(ARCHIVE) == 48
W, H = 1849, 1200


def sources():
    camera = (GAME / "DioramaCamera.swift").read_text()
    cabin = (GAME / "Cabin.swift").read_text()
    world = (GAME / "VenueLayers.swift").read_text()
    art = (GAME / "Cutaway.swift").read_text()
    for fragment in ("tablet ? 0.66", "0.66", "0.61", "1.55", "0.85", "1.8", "0.65", "0.58",
                     "SKCameraNode()", "safeAreaInsets", "seatSize * manual < 56", "duration: 1.1",
                     "room.maskNode = aperture", "room.addChild(root)", "let pad: CGFloat = 8",
                     "let topHeight: CGFloat = 54", "let edge: CGFloat = 5", "let rail: CGFloat = 54",
                     "playFrame.width / scale", "playFrame.height / scale"):
        assert fragment in camera, fragment
    assert 'duration: reduced ? 0 : 0.25' in camera
    assert 'SignCache()' in (GAME / "RiderSigns.swift").read_text()
    assert 'Viewport(' in (GAME / "RiderSigns.swift").read_text()
    assert 'GutterRect' in (ROOT / 'flow/MarkerLayout.swift').read_text()
    assert 'PlayWindow.compact(' in (GAME / 'RiderSigns.swift').read_text()
    assert 'seat.slot.' in world and 'for slot in bus.venueLayout.slots' in cabin
    for fragment in ("Art.planSize.height - CGFloat(seat.y)", ".adding(0, -112)", ".adding(0, -74)",
                     "pitch / 306", "max(56 / unit, pitch)", "dx <= width && dy <= height", "height: CGFloat = 236",
                     "height *= 0.963", "signs.draw(", "exterior: backdrop"):
        assert fragment in cabin, fragment
    for fragment in ("262 * scale", "223 * scale", "ride * 154", "ride * 52", "front.alpha = opacity",
                     ".adding(0, 74)"):
        assert fragment in world, fragment
    assert "2532 / Art.planSize.width" in art
    # The old runtime atlas dictionary resolved to red Xs on the simulator.
    # Check every production texture page and the direct path.
    assert "SKTextureAtlas(dictionary:" not in art and "SKTexture(image: image)" in art
    for key in ("shellBack", "shellFront", "seat", "bench", "mouse", "pavement"):
        assert f'"{key}": render(' in art and f'"{key}"' in world
    assert "0.18 - min(1" in camera and "0.55)) * 0.1" in camera
    assert "UIImage(contentsOfFile:" not in (GAME / "Art.swift").read_text()
    assert "root.sprite(" not in cabin.split("func burst(", 1)[1].split("func draw(", 1)[0]
    assert "bus.advance(" not in camera and "SeatCore" not in camera
    bindings = (GAME / "ScenicArt.swift").read_text().split("static func binding", 1)[1].split("static let", 1)[0]
    for cue in "landmark tunnel glare band construction horn bakery fishmarket flowers".split():
        assert f"case .{cue}:" in bindings, cue


# Landscape bounds and insets in points. The simulator also measures UIKit
# views and the actual SpriteKit inverse transform in the tour.
DEVICES = {
    "SE": (667, 375, 0, 0, 0, 0, 0.66),
    "12": (844, 390, 47, 47, 0, 21, 0.61),
    "15": (852, 393, 59, 59, 0, 21, 0.61),
    "Max": (956, 440, 62, 62, 0, 21, 0.61),
    "iPad": (1024, 768, 0, 0, 24, 20, 0.66),
    "iPad 11": (1194, 834, 0, 0, 24, 20, 0.66),
}


def window(device):
    w, h, left, right, top, bottom, share = DEVICES[device]
    safe = w - left - right
    width = math.ceil(min(safe - 226, safe * share))
    side = min(150, math.floor((safe - width) / 2) - 13)
    x = left + (safe - width) / 2
    y = top + 62
    assert side >= 100 and h - y - bottom - 59 > 160
    low, high = (.6, .72) if device.startswith('iPad') else ((.64, 1) if device == 'SE' else (.55, .65))
    assert low <= width/safe <= high, (device, width/safe)
    height = h - y - bottom - 5
    unit = min(width / W, safe * share / W, height / H)
    assert abs(unit * W / safe - share) < 1E-6, (device, unit * W / safe)
    assert x - (left + 5 + side) >= 8
    assert w - right - 5 - side - (x + width) >= 8
    assert y - (top + 54) >= 8
    return width, height, unit


def intersection(a, b):
    x, y, width, height = a
    xx, yy, w, h = b
    return max(0, min(x+width, xx+w) - max(x, xx)) * max(0, min(y+height, yy+h) - max(y, yy))


def seat_boxes(points, pitch, plan):
    seats = [(x - pitch / 2, y - pitch / 2, pitch, pitch) for x, y in points]
    riders = [(x - 99, y - 109, 198, 221) for x, y in points]
    faces = [(x - 78, y - 74, 156, 102) for x, y in points]
    for path in plan["aisle"] + plan["doors"]:
        zone = tuple(path[key] for key in ("x", "y", "width", "height"))
        assert all(intersection(box, zone) == 0 for box in seats + riders), path
    for i, seat in enumerate(seats):
        assert all(intersection(seat, other) <= pitch * pitch * .05 for other in seats[:i])
        for j, body in enumerate(riders):
            if i == j:
                continue
            face = faces[i]
            assert intersection(body, face) <= face[2] * face[3] * .15
    return seats


def hit(centers, px, py, unit, pitch, props=()):
    in_prop = any(p['x'] <= px <= p['x'] + p['width'] and
                  p['y'] <= py <= p['y'] + p['height'] for p in props)
    best = math.inf
    candidate = None
    radius = max(56 / unit, pitch) / 2
    for i, (x, y) in enumerate(centers):
        dx, dy = abs(x - px), abs(y - py)
        d = dx * dx + dy * dy
        if in_prop and max(dx, dy) > pitch / 2:
            continue
        if d < best and max(dx, dy) <= radius:
            candidate, best = i, d
    return candidate


def compact_tablet():
    # A portrait Split View has no side columns. Verify the independent
    # header strip and footer on every integral supported compact width.
    count = 0
    for width in range(320, 600):
        for height in (430, 768, 1024):
            play_width = math.ceil(width * .66)
            play_y = 54 + 44 + 8
            paper_width = min(150, (width - 18) / 2)
            paper_height = min(240, math.floor(.34 * height))
            bottom = height - paper_height - 5
            assert bottom - 8 > play_y and .60 <= play_width / width <= .72
            assert paper_width * 2 + 18 <= width and paper_width >= 100
            for n in range(1, 9):
                side = min(44, play_width // n)
                assert 22 <= side <= 44 and side * n <= play_width
                assert play_y - 8 - side >= 54
                count += 1
    print(f'INV-87 {count:,} compact tablet arrangements with independent top and bottom controls.')


def measure():
    compact_tablet()
    total = correct = boxes = transforms = props_tested = 0
    smallest = math.inf
    worst = 1
    for path in ARCHIVE:
        data = json.loads(path.read_text())
        plan = data["graph"]["layout"]
        pitch = plan["pitch"]
        assert (plan["width"], plan["height"], pitch) == (W, H, 236)
        points = [(seat["x"], seat["y"]) for seat in data["graph"]["seats"]]
        boxes += len(seat_boxes(points, pitch, plan))
        # Nominal 56 pt touch padding grows beyond the slot in Split View.
        # Test it does not turn the center of the table or cab into a slot.
        props = plan['tables'] + (plan['focus'][:1] if plan['travel'] else [])
        for safe in (320, 375, 458, 512):
            unit = math.ceil(safe * 0.66) / W
            for prop in props:
                x, y = prop['x'] + prop['width'] / 2, prop['y'] + prop['height'] / 2
                assert hit(points, x, y, unit, pitch, props) is None, (path, safe, prop)
                props_tested += 1
            for i, (x, y) in enumerate(points):
                assert hit(points, x, y, unit, pitch, props) == i, (path, safe, i)
        for device in DEVICES:
            width, height, unit = window(device)
            size = max(56, pitch * unit)
            assert min(size, unit * 236 * .963 * .984) >= 44, device
            smallest = min(smallest, size)
            for zoom in (.85, 1, 1.55, 1.8):
                transforms += 1
                # Mask has constant extent in display points. At the two
                # close-ups, a moving pinch midpoint must reach every seat.
                for axis, frame, art in ((0, width, W), (1, height, H)):
                    travel = max(0, art * unit * .58 - frame / (2 * zoom))
                    for point in points:
                        d = abs(point[axis] - art / 2) * unit
                        if zoom <= 1:
                            assert (d + size / 2) * zoom <= frame / 2 + 1E-4
                        worst_edge = (max(0, d - travel) + size / 2) * zoom
                        assert worst_edge <= frame / 2 + 1E-4, (path, point, device, zoom)
            for prop in plan['tables'] + (plan['focus'][:1] if plan['travel'] else []):
                x, y = prop['x'] + prop['width'] / 2, prop['y'] + prop['height'] / 2
                assert hit(points, x, y, unit, pitch) is None, (path, device, prop)
            if device != "SE":
                continue
            for walkway in plan["aisle"] + plan["doors"]:
                for axis in (1, .25, .5, .75):
                    px = walkway["x"] + (walkway["width"] - 1) * axis
                    py = walkway["y"] + (walkway["height"] - 1) * axis
                    assert hit(points, px, py, unit, pitch) is None, (path, px, py)
            rng = random.Random(227 + data["id"])
            passed = 0
            for n in range(10_000):
                i = n % len(points)
                x, y = points[i]
                # Sample the entire scaled seat texture, including transparent corners.
                px = x + rng.uniform(-131, 131) * pitch / 306
                py = y + rng.uniform(-111.5, 111.5) * pitch / 306
                passed += hit(points, px, py, unit, pitch) == i
            correct += passed
            total += 10_000
            worst = min(worst, passed / 10_000)
            assert passed >= 9950, (path.name, passed)
    print(f"SE painted-pad hit model {correct:,}/{total:,}, worst stage {worst:.2%}.")
    print(f"INV-81 {props_tested} compact prop centers excluded from extra touch padding.")
    print(f"INV-50 {boxes} seat and rider boxes, clear paths. Smallest target {smallest:.2f} pt.")
    print(f"INV-57 {len(DEVICES)} profiles, {transforms} camera transforms. Minimum gutter 8 pt.")
    print("INV-67 aperture widths", {name: round(100 * window(name)[0] /
          (values[0] - values[2] - values[3]), 2) for name, values in DEVICES.items()})
    print("Native frame dumps and the live transform probe are separate simulator checks.")


if __name__ == "__main__":
    sources()
    measure()
