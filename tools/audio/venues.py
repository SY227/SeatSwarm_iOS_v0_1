"""Compose six soundscapes and five scores for the bus theme's harmonic timeline."""
import argparse
import subprocess
import numpy as np
from scipy.io import wavfile
from render import SR, OUT, BAR, BEAT, CHORDS, envelope, noise, tone, pitch, level, seconds

RATE = 32000  # 32k gives an exact multiple of 1024 AAC samples at both 20 and 60 s.
VENUES = ('bus', 'cafe', 'theater', 'wedding', 'ferry', 'concert')
sin, exp, tau = np.sin, np.exp, 2*np.pi


def print_track(path, samples):
    gap = abs(samples[-1] - samples[0])
    slope = level(np.diff(samples))
    print(f'{path.name:<20} {len(samples)/RATE:5.1f}s '
          f'{path.stat().st_size:7} bytes   {20*np.log10(level(samples)):5.1f} dB RMS   '
          f'{20*np.log10(abs(samples).max()):5.1f} dB peak   '
          f'boundary {gap:.6f}  step RMS {slope:.6f}', flush=True)


def verify(venue, layer):
    duration = 60 if layer == 'score' else 20
    path = OUT / f'{layer}-{venue}.m4a'
    stream = subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries',
                                      'stream=codec_name,sample_rate,channels', '-of', 'csv=p=0', str(path)])
    assert stream.decode().strip().split(',') == ['aac', str(RATE), '1'], path
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(path), '-f', 'f32le', '-'])
    samples = np.frombuffer(raw, dtype='<f4')
    print_track(path, samples)
    assert samples.size == RATE*duration and path.stat().st_size < 1_000_000
    assert .004 < level(samples) < .1 and np.max(abs(samples)) < .31
    assert abs(samples[-1] - samples[0]) < 2 * level(np.diff(samples))
    return float(abs(samples).max())


def encode(name, x, db, ceiling):
    scaled = x * (10 ** (db/20) / level(x))
    signal = ceiling*np.tanh(scaled/ceiling)
    # Tiny cosine ramps guard against player and codec differences at the join.
    n = int(.009 * SR)
    ramp = (1 - np.cos(np.linspace(0, np.pi, n))) * .5
    signal[:n] *= ramp
    signal[-n:] *= ramp[::-1]
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ac', '1', '-ar', str(SR),
                    '-i', '-', '-ar', str(RATE), '-c:a', 'aac', '-b:a', '88k',
                    '-movflags', 'faststart', str(OUT / (name+'.m4a'))],
                   input=signal.astype('<f4').tobytes(), check=True)


def layer(x, t, y, gain=1.):
    i = round(SR * t) % len(x)
    n = min(len(y), len(x)-i)
    x[i:i+n] += gain * y[:n]
    if n < len(y):
        x[:len(y)-n] += gain * y[n:]


def note(key, duration, voice):
    t = seconds(duration)
    f = pitch(key)
    if voice == 'string':
        drift = .035*tone(4.61, t) + .014*tone(3.9, t)
        x = tone(f,t,drift) + .59*tone(f*1.004,t,-drift) + .28*tone(f*2,t,drift) + .09*tone(f*3,t)
        return x * envelope(t,.145,.27) * exp(-t*.52)
    if voice == 'horn':
        x = tone(f,t) + .31*tone(f*2,t) + .107*tone(f*3,t) + .044*tone(f*4,t)
        return x * envelope(t,.16,.19) * exp(-t*.85)
    if voice == 'keys':
        x = tone(f,t, .52*tone(2*f,t)*exp(-t*9)) + .11*tone(f*2.002,t)
        return x * envelope(t,.005,.09) * exp(-t*2.9)
    if voice == 'glass':
        x = tone(f,t) + .13*tone(f*2.011,t)*exp(-t*4) + .056*tone(4.224*f,t)*exp(-t*8)
        return x * envelope(t,.008,.122) * exp(-t*2.35)
    if voice == 'flute':
        x = tone(f,t,.041*tone(5.2,t)) + .078*tone(f*3,t) + .02*noise(t,800,2700)
        return x * envelope(t,.088,.122) * exp(-t*.53)
    x = tone(f,t) + .33*tone(f*2,t)*exp(-t*3) + .19*tone(f*3,t)*exp(-t*4)
    return x * envelope(t,.003,.044) * exp(-t*3.2)


def score(venue):
    x = np.zeros(SR*60)
    for bar, chord in enumerate(CHORDS):
        def play(beat, degree, voice, gain, transpose=0, length=1.25):
            layer(x, bar*BAR + beat*BEAT, note(chord[degree]+transpose,length,voice),gain)
        phrase = bar % 8
        fifth = bar % 2 == 0
        if venue == 'cafe':
            # Brushed jazz waltz, tilted electric piano voicings and walking bass.
            play(0,0,'pluck',.9,0,1.55)
            play(2.51,2,'pluck',.33,-12)
            for beat in (.58, 1.99):
                for i in [1,2,4]:
                    play(beat+.013*i,i,'keys',.29)
            if phrase in (0,2,4,5):
                for beat, i in [(0,2),(1.60,4),(2.05,3)]:
                    play(beat,i,'keys',.4,12)
            for beat in (1.,2.):
                t=seconds(.29)
                layer(x,bar*BAR+beat*BEAT,noise(t,900,4600)*envelope(t,.018,.07)*exp(-t*12),.073)
        elif venue == 'theater':
            # Broad low-register strings, answer in a round horn tone.
            play(0,0,'string',.42,0,2.46)
            play(.09,2,'string',.24,0,2.32)
            play(.04,4,'horn',.43,0,2.2)
            if phrase in (2,6):
                for b,j in [(0,1),(1,3),(2.28,2)]: play(b,j,'glass',.28,12)
            if phrase in (1,5):
                play(1.1,3,'horn',.46,12,1.41)
        elif venue == 'wedding':
            # Sweeping string melody above broken harp chords.
            play(.01,0,'pluck',.72)
            for j,i in enumerate((1,2,3,4,3,2)):
                play(j/2,i,'pluck',.31)
            if phrase != 7:
                play(0,3 if fifth else 2,'string',.35,12,1.63)
                play(1.82,2 if fifth else 1,'string',.32,12,1.20)
            if phrase == 0: play(0,2,'glass',.17,24)
        elif venue == 'ferry':
            # Swaying bass, muted flute, slow answering bell.
            play(.07,0,'horn',.53,0,2.12)
            for j in (1,3): play(.56,j,'keys',.29)
            play(1.89,2,'glass',.22,12,1.9)
            if phrase not in (3,7):
                play(.12,2 if fifth else 3,'flute',.35,12,1.45)
                if fifth: play(1.61,1,'flute',.31,12,1.08)
        else:
            # Festival dance in six eighth notes, hand drum and glass bells.
            for j, idx in enumerate((0,2,1,3,1,2)):
                play(.5*j,idx,'pluck',.39 if j else .8)
            for b, i in [(0,4),(1.52,2),(2.02,3)]:
                play(b,i,'glass',.25,12)
            play(.6,2,'string',.26,0,1.59)
            for b, f in [(0,86),(1.5,122),(2,175)]:
                t = seconds(.37)
                pulse = tone(f,t,2.7*(1-exp(-20*t))) + .15*noise(t,220,910)
                layer(x,bar*BAR+b*BEAT,pulse * envelope(t,.003,.035)*exp(-t*15),.72)
    wet = x + np.roll(x, int(SR*.087))*.10 + np.roll(x, int(SR*.163))*.047
    encode('score-'+venue,wet,-24.9,.214)


def ambience(venue):
    t=seconds(20)
    def wind(lo,hi):
        y=noise(np.empty(len(t)+SR),lo,hi)
        phase=np.linspace(0,np.pi/2,SR)
        y[:SR] = y[:SR]*sin(phase)+y[-SR:]*np.cos(phase)
        return y[:len(t)]
    def tap(at,f,decay,g):
        z=seconds(.83)
        ch=(tone(f,z)+.32*tone(f*1.86,z)+.074*noise(z,370,1800))
        layer(x,at,ch*envelope(z,.004,.069)*exp(-decay*z),g)
    def rustle(at,d,lo,hi,g):
        z=seconds(d)
        layer(x,at,noise(z,lo,hi)*sin(np.pi*z/d)**1.8,g)
    def song(at,f):
        z=seconds(.31)
        chirp=sin(tau*f*(z+.017*sin(np.pi*z/.31)))
        layer(x,at,chirp*envelope(z,.014,.043)*sin(np.pi*z/.31),2.12)
    if venue == 'bus':
        x=wind(60,391)*(.49+.12*tone(.35,t)) + tone(98,t,.68*tone(.4,t))*.33
        x+=.14*wind(600,2100)
        for at in (3.1,8.4,15.1):
            rustle(at,.124,84,297,1.04)
            rustle(at+.27,.152,74,201,1.05)
        for i in (0,1):song(6.8+i*.24,1840-i*200)
    elif venue=='cafe':
        x=wind(135,751)*.36+.068*wind(880,3200)
        for at in (1.15,9.5,16.87):
            tap(at,1960,12,2.26)
            tap(at+.19,1641,19,1.3)
        for at in (4.0,11.27):
            rustle(at,1.37,430,3800,.31)
            rustle(at+.45,.54,530,1900,.21)
    elif venue=='theater':
        x=wind(88,421)*.59 + .26*tone(97.95,t)
        x+=.13*wind(1150,3100)*(.65+.34*tone(24,t))
        for at in (3.2,7.32,14.56):
            rustle(at,.57,570,2100,.28)
            tap(at+.33,404,16,1.36)
    elif venue=='wedding':
        x=wind(164,535)*.44+wind(610,2300)*(.155+.066*tone(.3,t))
        for at in (1.81,10.8,16.4):
            song(at,1466)
            song(at+.27,1850)
            song(at+.56,1594)
        rustle(5.53,4,260,1460,.36)
    elif venue=='ferry':
        x=wind(55,321)*.48+tone(73.45,t,.52*tone(.25,t))*.22
        x+=wind(680,2800)*(.19+.13*tone(.3,t))
        for i,at in enumerate((.12,3.8,8.1,12.72,16.95)):
            rustle(at,2.16,315,1700,.53)
            rustle(at+.89,1.43,970,3760,.19)
        tap(6.68,734,4,1.69)
        tap(7.09,880,4,1.34)
    else:
        x=wind(135,780)*.58+wind(1300,3800)*.09
        for at in (1.27,9.78,15.15):
            rustle(at,1.49,410,1750,.42)
            for j in range(26):rustle(at+j*.05,.056,800,2900,.39)
            tap(at+1.26,118,6,2.04)
    encode('air-'+venue,x,-33.8 if venue=='theater' else -35,.102)


def check():
    air_peak = max(verify(v, 'air') for v in VENUES)
    cue_peak = max(verify(v, 'score') for v in VENUES[1:])
    stems = [wavfile.read(OUT / (v+'.wav'))[1] / 32768 for v in ['journey','sunshine']]
    dry = max(abs(stems[0]).max(), cue_peak)
    music = .77*dry + .57*abs(stems[1]).max()
    hits = sorted(abs(wavfile.read(p)[1]/32768).max() for p in OUT.glob('*.wav')
                  if p.stem not in ('journey','sunshine'))
    peak = music + .62*air_peak + .85*sum(hits[-2:])
    print(f'Steady-state conservative peak bound {20*np.log10(peak):.1f} dBFS')
    assert peak < .95


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--check',action='store_true')
    args=parser.parse_args()
    if not args.check:
        for venue in VENUES:
            ambience(venue)
            if venue!='bus':score(venue)
    check()
