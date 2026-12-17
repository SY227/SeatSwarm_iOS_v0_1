"""D52. Cut two bars from the lossless lead, preserving the settlement tail."""
from pathlib import Path
import ast
import numpy as np

RATE = 32000
EDGE_MS = 9
GENERATOR = Path(__file__).resolve().parents[1] / 'audio/drive.py'


def offsets():
    tree = ast.parse(GENERATOR.read_text())
    bars = next(ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign) and
                any(isinstance(t, ast.Name) and t.id == 'MOTIF_BAR' for t in n.targets))
    seconds = {k: 2*v for k, v in bars.items()}
    if seconds != dict(bus=0, cafe=8, theater=32, wedding=48, ferry=64, concert=24):
        raise ValueError('Entry bars changed. Review D52 and recut all six stings.')
    return seconds


def ramp(samples):
    n = int(RATE * EDGE_MS / 1000)
    envelope = np.sin(np.linspace(0, np.pi/2, n))[:, None]
    samples[:n] *= envelope
    samples[-n:] *= envelope[::-1]


def cut(lead, offset_s):
    """Stereo float PCM at 32 kHz. No leading trim, retiming or quantization."""
    start = round(offset_s * RATE)
    if start < 0 or lead.ndim != 2 or lead.shape[1] != 2:
        raise ValueError('Expected a nonnegative entry and stereo PCM')
    segment = lead[start:start+4*RATE].copy()
    if segment.shape != (4 * RATE, 2):
        raise ValueError('Lead is too short for a two-bar cut')
    ramp(segment)
    # Settlement starts at 2.8 s. Reject a missing, nonfinite or digital-silence tail.
    tail = segment[round(2.8 * RATE):]
    if not np.all(np.isfinite(segment)) or not np.any(tail):
        raise ValueError('Missing settlement tail')
    return segment
