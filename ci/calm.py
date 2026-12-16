#!/usr/bin/env python3
"""INV-51. Measure the actual baked layers and the six composited Z0 frames."""
from pathlib import Path
import json
import math
import struct
import subprocess
import sys
import tempfile


def raster(path):
    with tempfile.TemporaryDirectory() as tmp:
        dest = Path(tmp) / 'sample.bmp'
        subprocess.run(['sips', '-Z', '560', '-s', 'format', 'bmp', str(path), '--out', str(dest)],
                       check=True, stdout=subprocess.DEVNULL)
        data = dest.read_bytes()
    assert data.startswith(b'BM')
    start, = struct.unpack_from('<I', data, 10)
    w, h = struct.unpack_from('<ii', data, 18)
    bits, = struct.unpack_from('<H', data, 28)
    assert 0 < w <= 560 and 0 < abs(h) <= 560 and bits in (24, 32)
    stride = bits // 8
    pitch = (w * stride + 3) // 4 * 4
    pixels = [[data[i:i + 3] for i in range(pos, pos + w * stride, stride)]
              for pos in range(start, start + abs(h) * pitch, pitch)]
    return pixels[::-1] if h > 0 else pixels


def metrics(image, mask=lambda x, y: True):
    grey = [[(54 * r + 183 * g + 19 * b) >> 8 for b, g, r in row] for row in image]
    count = edges = 0
    saturation = 0.
    for y in range(1, len(image) - 1):
        up, here, down = grey[y - 1:y + 2]
        for x in range(1, len(here) - 1):
            if not mask(x, y):
                continue
            rgb = image[y][x]
            saturation += (max(rgb) - min(rgb)) / max(1, max(rgb))
            gx = up[x+1] - up[x-1] + 2*(here[x+1] - here[x-1]) + down[x+1] - down[x-1]
            gy = down[x-1] - up[x-1] + 2*(down[x] - up[x]) + down[x+1] - up[x+1]
            edges += gx*gx + gy*gy >= 96*96
            count += 1
    assert count >= 2500, f'Insufficient background/interior pixels {count}'
    return saturation / count, edges / count


def ensure(name, inside, outside):
    assert min(inside) > 0, f'{name} has no measurable interior'
    color, edges = (b / a for a, b in zip(inside, outside))
    message = f'INV-51 {name} saturation ratio {color:.3f} Sobel density ratio {edges:.3f}'
    print(message, flush=True)
    assert color <= .6 and edges <= .7, message


def capture(path, layout):
    image = raster(path)
    _, _, w, h = layout['canvas']
    sx, sy = len(image[0]) / w, len(image) / h
    assert math.isclose(sx, sy, rel_tol=.02), f'Unexpected orientation {path}'
    def box(rect, pad):
        x, y, width, height = rect
        return ((x - pad) * sx, (y - pad) * sy, (x + width + pad) * sx, (y + height + pad) * sy)
    def within(x, y, rect):
        left, top, right, bottom = rect
        return left <= x <= right and top <= y <= bottom
    # Leave a guard band for drop shadows on the paper props. Controls
    # are excluded, but the moving verge, scenery and lamps still count.
    play = box(layout['play'], -2)
    controls = [box(r, 7) for r in layout['controls'].values()]
    controls.append(box(layout['play'], 3))
    inside = metrics(image, lambda x, y: within(x, y, play))
    outside = metrics(image, lambda x, y: not any(within(x, y, r) for r in controls))
    ensure(path.name, inside, outside)


def main(report, samples):
    screens = json.loads(report.read_text())
    prefix = report.stem.removesuffix('-layout')
    for venue in ('bus', 'cafe', 'theater', 'wedding', 'ferry', 'concert'):
        values = [metrics(raster(samples / f'Palette-{venue}-{kind}.png'))
                  for kind in ('interior', 'exterior')]
        ensure(f'{venue} bake', *values)
        capture(next(report.parent.glob(f'{prefix}-{venue}.*')), screens[venue])


if __name__ == '__main__':
    main(*map(Path, sys.argv[1:]))
