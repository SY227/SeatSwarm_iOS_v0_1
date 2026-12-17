"""Find the child rendered on ClarityHost's black canvas before rotating it."""
import struct
import sys
from pathlib import Path

SIZES = {'iPhone': (874, 402), 'SE': (667, 375), 'iPad': (1376, 1032), 'narrow': (458, 1032)}


def locate(data, profile):
    if data[:2] != b'BM' or len(data) < 54:
        raise ValueError('Missing simulator bitmap')
    offset, = struct.unpack_from('<I', data, 10)
    width, height = struct.unpack_from('<ii', data, 18)
    bits, = struct.unpack_from('<H', data, 28)
    w, h = width, abs(height)
    size = bits // 8
    stride = (w * size + 3) & ~3
    if not (bits in (24, 32) and w > 0 and h > 0 and len(data) >= offset + h * stride):
        raise ValueError('Invalid simulator bitmap')

    def lit(x, y):
        row = h - 1 - y if height > 0 else y
        pixel = offset + row * stride + x * size
        return max(data[pixel:pixel + 3]) > 24

    # Multiple scan lines discard isolated artifacts and accommodate rounded corners.
    # The narrow child can have black padding on all four sides.
    def bounds(length, cross, sample):
        lanes = [cross * n // 20 for n in range(8, 13)]
        def edge(indices):
            for i in indices:
                if sum(sample(i, j) for j in lanes) >= 3:
                    return i
            raise ValueError('Missing child content')
        return edge(range(length)), edge(reversed(range(length))) + 1

    left, right = bounds(w, h, lit)
    top, bottom = bounds(h, w, lambda y, x: lit(x, y))
    a, b = SIZES[profile]
    x, y = right - left, bottom - top
    rotate = (x > y) != (a > b)
    if rotate:
        x, y = y, x
    if abs(x * b - y * a) > 2 * (a + b):
        raise ValueError(f'Unexpected {profile} content bounds {x}x{y}')
    return left, top, right, bottom, rotate


if __name__ == '__main__':
    l, t, r, b, rotate = locate(Path(sys.argv[1]).read_bytes(), sys.argv[2])
    print(t, l, b - t, r - l, int(rotate))
