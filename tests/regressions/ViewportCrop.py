"""Keep the whole child view when simulator pixels and window orientation disagree."""
from pathlib import Path
import struct
import sys
import unittest

root = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(root / 'ci'))


def capture(w, h, box, top_down=False):
    left, top, right, bottom = box
    stride = (w * 3 + 3) & ~3
    data = bytearray(54 + h * stride)
    struct.pack_into('<2sI4xIIiiHH', data, 0, b'BM', len(data), 54, 40, w, -h if top_down else h, 1, 24)
    for y in range(top, bottom):
        offset = 54 + (y if top_down else h - y - 1) * stride + left * 3
        data[offset:offset + (right-left)*3] = b'\x88\x45\x33' * (right-left)
    return data


class ViewportCrop(unittest.TestCase):
    def test_host_does_not_decide_orientation(self):
        # The iPad reported landscape, but the portrait raster already contained
        # the child upright. Rotating it first cropped off both side controls.
        shell = (root / 'ci/clarity-shots.sh').read_text()
        self.assertFalse('[[ $orientation == landscape ]] && (( h>w ))' in shell,
                         'A landscape window can contain an upright child in portrait pixels')
        self.assertIn('viewport_crop.py', shell)
        from viewport_crop import locate
        boxes = {'iPhone': (0, 90, 207, 185), 'SE': (0, 80, 207, 196),
                 'iPad': (0, 60, 207, 215), 'narrow': (69, 60, 138, 215)}
        for name, box in boxes.items():
            for direction in (False, True):
                self.assertEqual(locate(capture(207, 275, box, direction), name), (*box, False))
        self.assertEqual(locate(capture(207, 275, (56, 34, 151, 241)), 'iPhone'),
                         (56, 34, 151, 241, True))
        with self.assertRaises(ValueError):
            locate(capture(207, 275, (0, 0, 0, 0)), 'iPad')
        with self.assertRaises(ValueError):
            locate(capture(207, 275, (13, 48, 193, 228)), 'iPhone')


if __name__ == '__main__':
    unittest.main()
