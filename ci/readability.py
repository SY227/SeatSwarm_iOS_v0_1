#!/usr/bin/env python3
"""Sample deployed rider textures and static posture parameters, without SpriteKit or Pillow.

The frame is a common 32 pt sprite canvas at 3x with the same foot anchor in both
poses. Neither sprite is registered to maximize the score. This is an asset check.
It cannot measure what a player sees in a moving scene or on a physical phone.
"""
import math
import re
import struct
import unittest
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / 'app/Render/Gameplay'
CAST = ROOT / 'app/Assets/Cast'
N = 96
SIZE = 443
GRAY = 128
NAMES = 'cat owl parrot skunk bunny duckling parentDuck dog'.split()


def rgba(path):
    """Read the noninterlaced 8-bit RGBA files supplied in the ride bundle."""
    data = path.read_bytes()
    assert data[:8] == b'\x89PNG\r\n\x1a\n'
    offset = 8
    compressed = bytearray()
    while offset + 12 <= len(data):
        n, name = struct.unpack_from('>I4s', data, offset)
        block = data[offset + 8:offset + 8 + n]
        checksum, = struct.unpack_from('>I', data, offset + n + 8)
        assert zlib.crc32(name + block) == checksum
        if name == b'IHDR':
            assert struct.unpack('>IIBBBBB', block) == (SIZE, SIZE, 8, 6, 0, 0, 0), path
        elif name == b'IDAT':
            compressed.extend(block)
        offset += n + 12
    decoded = zlib.decompress(compressed)
    width = SIZE * 4
    assert len(decoded) == SIZE * (width + 1)
    previous = bytes(width)
    rows = []
    for i in range(0, len(decoded), width + 1):
        mode = decoded[i]
        line = bytearray(decoded[i + 1:i + 1 + width])
        assert mode in range(5)
        if mode:
            for x, value in enumerate(line):
                l = line[x - 4] if x >= 4 else 0
                t = previous[x]
                if mode == 1:
                    predictor = l
                elif mode == 2:
                    predictor = t
                elif mode == 3:
                    predictor = (l + t) // 2
                else:
                    ul = previous[x - 4] if x >= 4 else 0
                    dl, dt, dul = abs(t - ul), abs(l - ul), abs(l + t - 2 * ul)
                    predictor = l if dl <= dt and dl <= dul else t if dt <= dul else ul
                line[x] = (value + predictor) & 255
        rows.append(line)
        previous = line
    return rows


def sample(rows, pose, shade):
    sx, sy, angle, dx, dy, opacity = pose
    c, s = math.cos(angle), math.sin(angle)
    for y in range(N):
        for x in range(N):
            px = ((x + 0.5) / N - 0.50) * SIZE - dx
            py = (0.96 - (y + 0.5) / N) * SIZE - dy
            u = (px * c + py * s) / sx + 0.50 * SIZE - 0.5
            v = 0.96 * SIZE - (py * c - px * s) / sy - 0.5
            # Bilinear sample of premultiplied Y and alpha, composited on neutral gray.
            luminance, coverage = float(GRAY), 0.0
            for j in (math.floor(v), math.floor(v) + 1):
                for i in (math.floor(u), math.floor(u) + 1):
                    if not (0 <= i < SIZE and 0 <= j < SIZE):
                        continue
                    r, g, b, a = rows[j][i * 4:i * 4 + 4]
                    weight = (1 - abs(i - u)) * (1 - abs(j - v)) * a / 255
                    value = (0.299 * r + 0.587 * g + 0.114 * b) * (1 - opacity) + shade * opacity
                    luminance += (value - GRAY) * weight
                    coverage += weight
            yield luminance, coverage >= 0.5


def se_height(rows, pose, crouching):
    """Lower bound at the 667 x 375 overview, including the idle breathing cycle.

    The horizontal extrema of every occupied row suffice to measure the height
    of the silhouette under rotation. Sample the idle lean from -0.18 to 0.18.
    """
    sx, sy, angle, _, _, _ = pose
    c, s = math.cos(angle), math.sin(angle)
    table = bytes(i >= 128 for i in range(256))
    points = []
    for j, row in enumerate(rows):
        mask = row[3::4].translate(table)
        if 1 in mask:
            for i in (mask.find(b'\1'), mask.rfind(b'\1')):
                x = (i + 0.5 - SIZE / 2) * sx
                y = (SIZE * 0.96 - j - 0.5) * sy
                points.append((c * x - s * y, s * x + c * y))
    low = float('inf')
    for i in range(-18, 19):
        c, s = math.cos(i / 100), math.sin(i / 100)
        heights = [x * s + y * c for x, y in points]
        low = min(low, max(heights) - min(heights))
    # Minimum sprite size and compression in Cabin.draw, then DioramaCamera.layout.
    return low / SIZE * 236 * (0.963 if crouching else 1) * 0.984 * (667 * 0.66 / 1849)


def metrics(first, second):
    pairs = list(zip(first, second))
    union = sum(a[1] or b[1] for a, b in pairs)
    iou = sum(a[1] and b[1] for a, b in pairs) / union
    return iou, sum(abs(a[0] - b[0]) for a, b in pairs) / (N * N)


class ReadabilityTests(unittest.TestCase):
    def test_badge_render_gate(self):
        source = (GAME / 'RuleArt.swift').read_text().split('static func badgesReadable()', 1)[1]
        for check in ('CGColorSpaceCreateDeviceGray()', 'func half(', 'RuleStatus.satisfied, .violated, .pending',
                      'for preview in [false, true]', 'small.count > 32'):
            self.assertIn(check, source)
        self.assertIn('RuleArt.badgesReadable()', (ROOT / 'app/Debug/Tour.swift').read_text())

    def test_static_poses(self):
        source = (GAME / 'RiderFeel.swift').read_text()
        cabin = (GAME / 'Cabin.swift').read_text()
        camera = (GAME / 'DioramaCamera.swift').read_text()
        for bound in ('var height: CGFloat = 236', 'height *= 0.963', 'sin(phase) * 0.016'):
            self.assertIn(bound, cabin, 'Update the SE silhouette fixture to match the actual rider geometry.')
        self.assertIn('0.66', camera)
        art = (GAME / 'Art.swift').read_text()
        self.assertEqual(re.findall(r'"(\w+)"', art.split('let names = [')[1].split(']')[0]), NAMES)
        def numbers(key):
            value = source.split('let ' + key + ':')[1].split('=', 1)[1].split(']', 1)[0]
            return list(map(float, re.findall(r'-?\d+\.?\d*', value)))
        size, offsets = numbers('upright'), numbers('crouch')
        self.assertEqual(len(size), len(NAMES))
        self.assertEqual(len(offsets), len(NAMES) * 6)
        shade = source.split('let shade = UIColor(')[1].split(')')[0]
        rgb = [float(x) for x in re.findall(r':\s*([0-9.]+)', shade)]
        self.assertEqual(len(rgb), 4)
        gray = sum(value * weight for value, weight in zip(rgb, [0.299, 0.587, 0.114])) * 255
        self.assertIn('Self.crouch[i]', source)
        self.assertIn('Self.upright[i]', source)
        print('ReadabilityTests: 96 px, RGBA on 128 gray. Lower IoU and higher delta are better.')
        for i, name in enumerate(NAMES):
            with self.subTest(rider=name):
                a = rgba(CAST / (name + '0.png'))
                b = rgba(CAST / (name + '1.png'))
                up = (size[i], size[i], 0, 0, 0, 0)
                down = offsets[6 * i:6 * i + 6]
                iou, delta = metrics(sample(a, up, gray), sample(b, down, gray))
                uneasy = (abs(down[0]) * 0.95, down[1] * 1.04, -down[2] * 0.43, *down[3:])
                height = min(se_height(a, up, False), se_height(b, down, True), se_height(b, uneasy, True))
                print(f'{name:11}  IoU {iou:.3f}   mean grayscale delta {delta:.2f}   SE model {height:.2f} pt')
                self.assertGreaterEqual(height, 44.0)
                self.assertLessEqual(iou, 0.80)
                self.assertGreaterEqual(delta, 18.0)


if __name__ == '__main__':
    unittest.main()
