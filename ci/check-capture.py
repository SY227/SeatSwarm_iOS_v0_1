"""Detect the red-on-white placeholder that passed scene hierarchy checks in Build 3."""
from pathlib import Path
import struct
import subprocess
import sys
import tempfile


def inspect_bmp(data):
    assert data.startswith(b"BM"), "Expected a BMP capture"
    offset, = struct.unpack_from("<I", data, 10)
    w, h = struct.unpack_from("<ii", data, 18)
    bits, = struct.unpack_from("<H", data, 28)
    assert 0 < w <= 2048 and 0 < abs(h) <= 2048 and bits in (24, 32)
    size = bits // 8
    step = (w * size + 3) // 4 * 4
    assert len(data) >= offset + abs(h)*step
    red, white = 0, 0
    for y in range(abs(h)):
        start = offset + step * y
        for i in range(start, start+w*size, size):
            b, g, r = data[i:i+3]
            red += r > 189 and g < 65 and b < 45
            white += min(r, g, b) > 237
    pixels = abs(w*h)
    if red > pixels * .055 and white > pixels * .12:
        raise ValueError(f"Possible missing texture, red {red/pixels:.1%}, white {white/pixels:.1%}")


def inspect(path):
    if path.suffix == '.bmp':
        return inspect_bmp(path.read_bytes())
    with tempfile.TemporaryDirectory() as scratch:
        sample = Path(scratch) / 'overview.bmp'
        subprocess.run(['sips', '-Z', '400', '-s', 'format', 'bmp', str(path), '--out', str(sample)],
                       check=True, stdout=subprocess.DEVNULL)
        inspect_bmp(sample.read_bytes())


if __name__ == '__main__':
    for arg in sys.argv[1:]:
        try:
            inspect(Path(arg))
        except ValueError as e:
            sys.exit(f'{arg}: {e}')
