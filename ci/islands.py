"""INV-76. Check the topology of the actual baked venue layers, without Pillow."""
import argparse
from pathlib import Path
import struct
import zlib

VENUES = 'bus cafe theater wedding ferry concert'.split()


def alpha(path):
    data = path.read_bytes()
    assert data[:8] == b'\x89PNG\r\n\x1a\n', path
    pos, payload = 8, bytearray()
    while pos < len(data):
        n, key = struct.unpack_from('>I4s', data, pos)
        chunk = data[pos + 8:pos + 8 + n]
        if key == b'IHDR':
            w, h, bits, kind, _, _, interlace = struct.unpack('>IIBBBBB', chunk)
            assert kind == 6 and bits == 8 and not interlace and max(w, h) <= 1024, path
        if key == b'IDAT':
            payload.extend(chunk)
        pos += n + 12
    scan = zlib.decompress(payload)
    stride = w * 4 + 1
    assert len(scan) == h * stride, path
    output = []
    # PNG filters work on independent byte lanes. The alpha lane only needs
    # its own left and top neighbors, never the image's colour profile.
    prev = bytearray(w + 1)
    for y in range(h):
        start = stride * y
        mode = scan[start]
        assert 0 <= mode <= 4, path
        row = bytearray(w + 1)
        for x in range(1, w + 1):
            a, b, c = row[x - 1], prev[x], prev[x - 1]
            if mode == 4:
                pa, pb, pc = abs(b-c), abs(a-c), abs(a+b-c-c)
                offset = a if pa <= pb and pa <= pc else b if pb <= pc else c
            else:
                offset = (0, a, b, (a+b)//2)[mode]
            row[x] = (scan[start + x * 4] + offset) & 255
        output.append(row[1:])
        prev = row
    return output


def verify(rear, front, *, ferry=False):
    """The deck must be a single connected silhouette. Glass may have holes
    but every opaque pane must be attached to that shared deck mask."""
    h, w = len(rear), len(rear[0])
    assert h == len(front) and all(len(row) == w for row in rear + front)
    mask = bytearray((w + 2) * (h + 2))
    step = w + 2
    for y, row in enumerate(rear):
        for x, value in enumerate(row):
            if front[y][x] >= 224 and value < 128:
                raise ValueError(f'Glass outside the shell at ({x}, {y})')
            if ferry and value >= 128:
                # Compare against the original 1849×1200 plan independently
                # of the sampled component. Include its 20-point lower rim
                # and one resampling pixel around the rounded hull.
                px, py = (x+.5)*1849/w, (y+.5)*1200/h
                dx = max(186-px, px-1663, 0)
                dy = max(192-py, py-1010, 0)
                if dx*dx + dy*dy > (180+max(1849/w, 1200/h))**2:
                    raise ValueError(f'Paint outside the rounded ferry hull at ({x}, {y})')
            if value >= 128:
                mask[(y + 1)*step + x + 1] = 1
    anchor = (h//2 + 1)*step + w//2 + 1
    if not mask[anchor]:
        raise ValueError('Missing deck center')
    pending = [anchor]
    mask[anchor] = 0
    while pending:
        i = pending.pop()
        for j in (i+1, i-1, i+step, i-step):
            if mask[j]:
                mask[j] = 0
                pending.append(j)
    if any(mask):
        raise ValueError(f'{sum(mask)} disconnected opaque pixels')


def self_test():
    deck = [bytearray(64) for _ in range(64)]
    glass = [bytearray(64) for _ in range(64)]
    for y in range(10, 54):
        deck[y][10:54] = b'\xff' * 44
    glass[30][27] = 255
    verify(deck, glass)
    for layer in [deck, glass]:
        layer[1][2] = 255
        try:
            verify(deck, glass)
        except ValueError:
            pass
        else:
            raise AssertionError('Accepted a detached island')
        layer[1][2] = 0
    src = Path(__file__).resolve().parents[1] / 'app'
    assert '"shellFront", "glass"' in (src/'Debug/PaletteSamples.swift').read_text()
    assert 'gangway(' in (src/'Render/Gameplay/Cutaway.swift').read_text()
    print('INV-76 negative controls rejected detached hull and glass pixels.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true')
    parser.add_argument('samples', type=Path, nargs='?')
    options = parser.parse_args()
    if options.self_test:
        self_test()
    if options.samples:
        for venue in VENUES:
            layers = [alpha(options.samples / f'Palette-{venue}-{kind}.png')
                      for kind in ('interior', 'glass')]
            verify(*layers, ferry=venue == 'ferry')
            print(f'INV-76 {venue} passed shell and glazing connected-component checks.')
    if not options.samples and not options.self_test:
        parser.error('Provide a palette directory or --self-test.')
