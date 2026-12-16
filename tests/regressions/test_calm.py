"""INV-51 guards the visual hierarchy of the roof-off playfield."""
import json
import runpy
import unittest
from pathlib import Path

root = Path(__file__).resolve().parents[2]
gate = runpy.run_path(str(root / 'ci' / 'calm.py'))


class CalmBackdrop(unittest.TestCase):
    def test_real_bakes_and_captures_are_checked(self):
        exports = ''.join(p.read_text() for p in (root / 'app').rglob('*.swift'))
        self.assertIn('Palette-', exports)
        self.assertIn('ci/calm.py', (root / 'ci' / 'mac-qa.sh').read_text())

    def test_legacy_driver_and_panes_leave_the_classic_graph_clear(self):
        legacy = json.loads((root / 'core/Venues/bus.json').read_text())
        furniture = (root / 'app/Render/Gameplay/RoomFurniture.swift').read_text()
        shell = (root / 'app/Render/Gameplay/Cutaway.swift').read_text()
        self.assertTrue('if stage.layout == nil' in furniture and 'legacyCab' in furniture)
        self.assertTrue('stage.graph.seats where seat.side != .none' in shell)
        for index, (x, y) in enumerate(legacy['seats']):
            self.assertGreaterEqual(y - 118, 292)
            if index in legacy['windows']:
                self.assertGreater(x - 118, 78)
                self.assertLess(x + 118, 1771)

    def test_release_gallery_rejects_stale_or_untracked_images(self):
        evidence = runpy.run_path(str(root / 'ci' / 'evidence.py'))
        evidence['self_test']()

    def test_ferry_corner_and_isolated_foreground(self):
        islands = runpy.run_path(str(root / 'ci' / 'islands.py'))
        # A gangway painted to the bottom of the old 1200-point door leaks
        # below the hull even when it touches the central deck component.
        deck = [bytearray(462) for _ in range(300)]
        glass = [bytearray(462) for _ in range(300)]
        for y in range(24, 284):
            deck[y][48:425] = b'\xff' * 377
        islands['verify'](deck, glass, ferry=True)
        glass[2][2] = 255
        with self.assertRaises(ValueError):
            islands['verify'](deck, glass, ferry=True)
        glass[2][2] = 0
        for y in range(196, 300):
            deck[y][395:432] = b'\xff' * 37
        with self.assertRaises(ValueError):
            islands['verify'](deck, glass, ferry=True)

    def test_can_reject_colour_and_edges_independently(self):
        def layer(a, b):
            return gate['metrics']([[a if (x // 4 + y // 4) % 2 else b for x in range(64)] for y in range(64)])
        inside = layer([0, 0, 240], [100, 200, 255])
        gate['ensure']('quiet', inside, layer([150, 153, 165], [143, 146, 160]))
        for backdrop in (layer([0, 0, 255], [0, 0, 255]), layer([0, 0, 0], [255, 255, 255])):
            with self.assertRaises(AssertionError):
                gate['ensure']('counterexample', inside, backdrop)


if __name__ == '__main__':
    unittest.main()
