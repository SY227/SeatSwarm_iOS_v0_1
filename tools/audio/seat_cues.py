"""Build the two-note reaction and a pre-mixed, one-voice 90 ms ladder at each length."""
import math
from pathlib import Path
import struct
import wave

DEST = Path(__file__).resolve().parents[2] / 'app/Assets/Sound/Six'
RATE = 24000


def write(name, frequencies, step, length, wooden):
    samples = [0.0] * int(RATE * (step * (len(frequencies) - 1) + length + .002))
    for index, hz in enumerate(frequencies):
        start = int(index * step * RATE)
        for i in range(int(length * RATE)):
            t = i / RATE
            phase = math.tau * hz * t
            if wooden:
                phase += 0.9 * math.sin(phase*.02)
                value = math.sin(phase) + .3*math.sin(2*phase) + .15*math.sin(3*phase)
                gate = math.sin(math.pi*t/length)**1.2
            else:
                value = math.sin(phase) + .29*math.sin(phase*2.002) + .08*math.sin(phase*3.01)
                gate = min(1,t/.003) * math.exp(-t*14) * min(1,(length-t)/.04)
            samples[start+i] += value * gate
    scale = (11200 if wooden else 7100)/max(map(abs, samples))
    with wave.open(str(DEST / (name+'.wav')), 'wb') as audio:
        audio.setparams((1,2,RATE,len(samples),'NONE',''))
        audio.writeframes(b''.join(struct.pack('<h', round(scale*v)) for v in samples))


if __name__ == '__main__':
    DEST.mkdir(parents=True, exist_ok=True)
    write('hmm', [247, 196], .117, .162, True)
    notes = [523.25, 659.25, 783.99, 880, 1046.50, 1318.51, 1567.98, 1760]
    for count in range(2, 9):
        write('chain'+str(count), notes[:count], .09, .31, False)
