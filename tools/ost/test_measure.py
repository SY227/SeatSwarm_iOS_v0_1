"""Offline negative controls for the OST meters. No changes to installed assets."""
import array
import csv
import json
import math
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import measure as m


class AcceptanceChecks(unittest.TestCase):
    def setUp(self):
        with (m.DOCS/'acceptance.csv').open(newline='') as src:
            self.rows = {r['file']:r for r in csv.DictReader(src)}
        pins = json.loads(m.REFERENCE.read_text())
        self.pins = {**pins['installed'], **pins['audition']}
        self.scores = {key:float(r['quote_corr']) for key,r in self.rows.items() if r['quote_corr']}

    def test_reject_changed_values(self):
        title = 'Drive/opening.m4a'
        for name, field, value in [
            (title, 'encoded_duration_s', '29.8'),
            (title, 'duration_s', '30.25'),
            (title, 'sample_rate', '44100'),
            (title, 'channels', '1'),
            (title, 'codec', 'opus'),
            (title, 'bitrate', '72000'),
            (title, 'lufs', '-20.0'),
            (title, 'true_peak_dbtp', '-5.9'),
            (title, 'loop_tail', 'active'),
            (title, 'start_snr_db', '-9.3'),
            (title, 'sha256', '0'*64),
            ('air-bus.m4a', 'lufs', '-31.9'),
            (m.FROWN, 'rms_dbfs', '-15.727')
        ]:
            with self.subTest(name=name, field=field):
                changed = {n:r.copy() for n,r in self.rows.items()}
                changed[name][field] = value
                with patch.object(m, 'quote_scores', return_value=self.scores):
                    m.assess(changed, self.pins)
                self.assertEqual(changed[name]['result'], 'FAIL')

    def test_correlation_boundary(self):
        key = 'Drive/sting-bus.m4a'
        self.scores[key] = 0.6
        with patch.object(m, 'quote_scores', return_value=self.scores):
            m.assess(self.rows, self.pins)
        self.assertEqual(self.rows[key]['result'], 'FAIL')

    def test_audio_at_the_join(self):
        for hz, active in [(440, False), (440, True), (466.16, False)]:
            head = [0.1*math.sin(i*2*math.pi*hz/m.RATE) for i in range(m.RATE//2)]
            # Short synthetic windows exercise the detector, never the duration test.
            raw = array.array('f', head + [0.09 if active else 0]*(2*m.RATE))
            if sys.byteorder != 'little':
                raw.byteswap()
            result = {'file':'Drive/color-bus.m4a'}
            m.loop_metrics(result, raw.tobytes())
            self.assertEqual(result['loop_tail']=='active', active)
            self.assertEqual(float(result['start_snr_db'])>=6, hz==440)

    def test_stale_sheet(self):
        with tempfile.TemporaryDirectory() as folder:
            target = Path(folder)/'sheet.csv'
            payload = m.serialize(self.rows)
            target.write_text(payload)
            m.fresh(self.rows,target)
            for broken in [payload+payload.splitlines()[1]+'\n',
                           payload.replace(self.rows[m.FROWN]['sha256'],'f'*64),
                           payload.replace(self.rows['Drive/opening.m4a']['duration_s'],'30.025000',1),
                           payload.replace('PASS','FAIL',1)]:
                target.write_text(broken)
                with self.assertRaises(ValueError):
                    m.fresh(self.rows,target)


if __name__ == '__main__':
    unittest.main()
