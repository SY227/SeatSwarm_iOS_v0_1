"""Reproduce the short paper and bell accents used by the rule readouts."""
from pathlib import Path
import math
import random
import struct
import wave

SOUND = Path(__file__).resolve().parents[2] / 'app' / 'Assets' / 'Sound'
RATE = 44100


def ring(t, frequency):
    if t < 0:
        return 0
    w = math.tau * t * frequency
    return min(1, t * 1000) * (math.sin(w) + .12 * math.sin(2.01 * w)) * math.exp(-33 * t)


def make(name, duration, voices, stamp=False):
    noise = random.Random(227)
    count = round(duration * RATE)
    with wave.open(str(SOUND / (name + '.wav')), 'wb') as dst:
        dst.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        data = bytearray()
        for i in range(count):
            t = i / RATE
            y = sum(ring(t - at, key) for at, key in voices) / max(len(voices), 1) ** .65
            if stamp:
                for delay, gain in ((0, 1), (.052, .43)):
                    dt = t - delay
                    if dt > 0:
                        y += gain * math.exp(-56 * dt) * (.42 * noise.uniform(-1, 1) + math.sin(
                            math.tau * (190 * dt - 260 * dt * dt)))
            data.extend(struct.pack('<h', round(4700 * y * min(1, (count - i) / 200))))
        dst.writeframes(data)


if __name__ == '__main__':
    make('ruleTick', .155, [(0, 1318.51), (.009, 1975.53)])
    make('ruleChord', .245, [(0, 659.25), (.012, 830.61), (.024, 987.77), (.034, 1318.51)])
    make('stamp', .175, [], True)
