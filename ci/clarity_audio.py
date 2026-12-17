"""Check the installed frown at its player gain against both chain3 gain states."""
from pathlib import Path
import wave, array, math, sys, re
root=Path(__file__).resolve().parents[1]
bus=(root/'app/Audio/BusAudio.swift').read_text()
gain=re.search(r'if name == "hmm" \{ effect.volume = ([.\d]+) \}',bus)
hmm=float(gain[1]) if gain else 1.0
assert 0<hmm<=1
def measure(k,vol):
    with wave.open(str(root/'app/Assets/Sound/Six'/(k+'.wav'))) as w:
        assert w.getsampwidth()==2 and w.getnchannels()==1
        x=array.array('h',w.readframes(w.getnframes()))
        if sys.byteorder=='big': x.byteswap()
    db=lambda v:20*math.log10(v*vol/32768)
    out=db(max(map(abs,x))),db(math.sqrt(sum(i*i for i in x)/len(x)))
    print(f'{k} gain {vol:.3f} peak {out[0]:.3f} RMS {out[1]:.3f} dBFS')
    return out
measure('hmm',1)
a=measure('hmm',hmm)
assert 'speaking ? 0.38 : 0.8' in bus
for vol in (.8,.38):
    b=measure('chain3',vol)
    if a[0]>b[0] or a[1]>b[1]:sys.exit('INV-110 FAIL frown exceeds chain3')
print('INV-110 PASS · output sample peak and RMS for both mix states')
