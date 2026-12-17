"""Replay the two documented typesetting failures and compare both frown panels."""
import csv
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/ost'))
from layout import wording


class ScoreRegression(unittest.TestCase):
    def test_counter(self):
        self.assertTrue(wording(8, [(0, 0, '六只茶杯，八隻爪子')]))
        self.assertFalse(wording(8, [(0, 0, '六隻茶杯，八隻爪子')]))

    def test_tempo(self):
        heading = [(0, 0, 'Three shorter forms')]
        self.assertTrue(wording(26, heading + [(10, 0, '96 BPM 下，標題')]))
        self.assertFalse(wording(26, heading + [(10, 0, '在 96 BPM 的速度下，標題')]))

    def test_frown(self):
        def rows(name):
            with (ROOT/'docs'/name).open(encoding='utf8') as stream:
                return {r['file']: r for r in csv.DictReader(stream)}
        original = rows('evidence/ost-v2/acceptance-before.csv')
        audition = rows('ost/acceptance.csv')
        frown = 'Six/hmm.wav'
        chain = 'Six/chain3.wav'
        self.assertEqual(len(original), 71)
        self.assertEqual(original.keys(), audition.keys())
        self.assertEqual({k for k in original if original[k]['sha256'] != audition[k]['sha256']}, {frown})
        self.assertGreater(float(original[frown]['rms_dbfs']), float(original[chain]['rms_dbfs']))
        self.assertLessEqual(float(audition[frown]['rms_dbfs']), float(audition[chain]['rms_dbfs']))


if __name__ == '__main__':
    unittest.main()
