"""Offline 90 BPM route score, original stings, cues and passenger calls.
Run from repo root with python3 -B tools/audio/drive.py. Python + SciPy + numpy + FFmpeg.
"""
import concurrent.futures as futures
import hashlib
import json
from math import pi
import re
import struct
import subprocess as sp
import sys

import numpy as np
import render
from render import SR, OUT, CHORDS, tone, noise, exp, sin, seconds, envelope, add, level, felt, chime
from scipy.io import wavfile
from venues import note, VENUES

DEST = OUT / 'Drive'
DEST.mkdir(exist_ok=True)
RIDE = ('cat', 'owl', 'parrot', 'skunk', 'bunny', 'duckling', 'parentDuck', 'dog')
CUES = ('landmark', 'tunnel', 'glare', 'band', 'construction', 'horn', 'bakery', 'fishmarket', 'flowers')
MUSIC = ['base-'+v for v in VENUES] + ['color-'+v for v in VENUES] + ['joy']
THEMES = {'opening': 30, 'lanternNight': 60, 'quietRideHome': 45}
LEADS = ['piano', 'keys', 'horn', 'string', 'flute', 'glass']
# Each venue opens on its own four-bar phrase of this score (zero-based).
MOTIF_BAR = {'bus':0, 'cafe':4, 'theater':16, 'wedding':24, 'ferry':32, 'concert':12}
# Shared D major progression. The middle eight visits the relative minor.
HARMONY = [0,1,2,3,4,5,6,7, 0,1,2,3,4,5,6,15,
           16,17,18,19,20,21,22,23, 2,3,4,5,6,2,20,21,
           24,25,26,27,28,29,30,31, 0,1,4,5,20,21,22,7]
# The three-note "window" figure is answered by a descending phrase.
TUNE = [
    [69,73,76], [71,69], [66], [], [67,71,74], [69,66], [64,67,71], [69],
    [69,73,76], [76,73,69], [66], [64,66], [67,71,79], [78], [76,71], [69],
    [71,74], [73,69], [69], [66,62], [64,67,71], [69,67], [66,69,74], [76],
    [78,74,71], [73,69], [71,67], [66], [67,71], [69,66], [64,66,67], [69],
    [71,74,79], [76,74], [73,69], [66], [67,71], [69,67,64], [66], [],
    [69,73,76], [71,69], [67,71,74], [69,66], [64,67,71], [69,73], [74], []
]


def voice(key, duration, which):
    if which == 'piano':
        return felt(key, .74)[:round(SR*duration)] * envelope(seconds(duration), .001, .12)
    if which == 'box':
        return chime(key)
    return note(key, duration, which)


def percussion(x, origin, beat, venue):
    if venue == 'concert':
        for offset, pitch in [(0, 88), (1.5, 117), (2, 174)]:
            t = seconds(.35)
            skin = tone(pitch, t, 2.6*(1-exp(-19*t))) + noise(t, 250, 1600)*.13
            add(x, origin+beat*offset, skin*exp(-14*t)*envelope(t,.003,.06)*.46)
    if venue in ('bus', 'cafe', 'concert'):
        for offset in (1.01, 2.02):
            t = seconds(.29)
            brush = noise(t, 770, 4350)*exp(-10*t)*envelope(t,.016,.06)
            add(x, origin+beat*offset, brush*(.095 if venue=='cafe' else .046), .35)


def motif(x, origin, beat, bar, idx, gain=1.):
    notes = TUNE[bar]
    if not notes:
        return
    # Distinct note order and articulation on the answer.
    if (bar%8 >= 4 or bar>=16) and idx in (1,3,5):
        notes = notes[::-1]
    patterns = [[0,1.55,2], [.06,1.02,2.58], [0,1,2], [.1,1.32,2.15], [.05,1.63,2.21], [0,.52,2]]
    times = patterns[idx]
    if len(notes)==2:
        times = [times[0], times[2] if idx!=1 else 1.61]
    for i, key in enumerate(notes):
        length = (times[i+1]-times[i])*beat+.24 if i+1<len(notes) else min(2.1,(3-times[i])*beat+.31)
        onset = origin+beat*times[i]
        add(x, onset, voice(key, length, LEADS[idx]) * (.72 if i else 1.) * gain, .16)
        if idx==2 and len(notes)==1:
            add(x, onset+.04, note(key-12, length, 'string')*.34*gain, -.12)


def accompaniment(x, origin, beat, bar, idx):
    chord = CHORDS[HARMONY[bar]]
    bass = ['pluck','pluck','string','pluck','horn','pluck'][idx]
    rhythm = ['pluck','keys','string','pluck','keys','pluck'][idx]
    add(x, origin, note(chord[0], 2.1, bass)*(.53 if idx in (2,4) else .95), -.04)
    if idx==1:
        add(x, origin+2.47*beat, note(chord[2]-12,.67,'pluck')*.47)
    notes = [
        [(0,1),(.58,2),(1,3),(1.57,4),(2,2),(2.55,3)],
        [(.59,1),(.605,2),(.62,4),(1.99,1),(2.01,2),(2.03,3)],
        [(.05,1),(.11,3),(.16,4)],
        [(0,1),(.5,2),(1,3),(1.5,4),(2,3),(2.5,2)],
        [(.52,1),(.54,3),(1.75,2),(1.77,4)],
        [(0,2),(.5,1),(1,3),(1.5,2),(2,1),(2.5,3)]
    ][idx]
    for i, (offset, degree) in enumerate(notes):
        if bar%8==7 and offset>1.3:
            continue
        strength = .34 if idx==2 else (.55 if i%2==0 else .38)
        key = chord[degree] + (12 if idx==3 and bar%4==2 and i>2 else 0)
        add(x, origin+offset*beat, note(key, 2.21 if idx==2 else 1.43, rhythm)*strength, -.28)
    percussion(x, origin, beat, VENUES[idx])


def score(name):
    x = np.zeros((96*SR,2))
    for bar in range(48):
        origin = 2*bar
        beat = 2/3
        chord = CHORDS[HARMONY[bar]]
        if name=='joy':
            # A countermelody on offbeats, leaving space in the first and final bar.
            if bar%8 not in (0,7):
                for j, degree in enumerate([2,4,3] if bar%2 else [1,3,4]):
                    add(x, origin+[.53,1.25,2.43][j]*beat,
                        note(chord[degree]+12, 1.02,'glass')*.34, .28)
            add(x, origin+.08, note(chord[1], 2.01, 'flute')*.38, -.32)
            if bar%4 in (1,2):
                add(x, origin+beat, note(chord[3]+12, 1.38, 'string')*.25, .1)
        else:
            role, venue = name.split('-')
            idx = VENUES.index(venue)
            if role=='base':
                accompaniment(x, origin, beat, bar, idx)
            else:
                motif(x, origin, beat, bar, idx)
                if bar%4==3:
                    for j, degree in enumerate([4,3,1]):
                        add(x, origin+(.52+j*.59)*beat,
                            note(chord[degree]+12, 1.14, 'keys' if idx%2 else 'glass')*.31,-.26)
    return x


def story(name):
    if name.startswith('sting-'):
        venue = name[6:]
        idx = VENUES.index(venue)
        # Quote the opening two bars on the same instrument, against a
        # plucked bass and a bell at each downbeat. Leave space for tails.
        x = np.zeros((SR*6,2))
        for i in range(2):
            bar = MOTIF_BAR[venue]+i
            chord = CHORDS[HARMONY[bar]]
            motif(x, 2*i, 2/3, bar, idx)
            add(x, 2*i, note(chord[0],1.8,'pluck')*.45, -.16)
            add(x, 2*i+.028, chime(chord[2]+12)*.18, .22)
        return x[:4*SR]
    x = np.zeros((SR*THEMES[name],2))
    if name=='quietRideHome':
        bars = list(range(8))+list(range(16,24))+list(range(40,48))
    elif name=='opening':
        bars = list(range(8))+list(range(40,48))
    else:
        bars = list(range(24))+list(range(40,48))
    beat = THEMES[name]/len(bars)/3
    for index, bar in enumerate(bars):
        start = index*beat*3
        if index==len(bars)-1:
            continue
        if name=='quietRideHome':
            chord = CHORDS[HARMONY[bar]]
            add(x, start, voice(chord[0]+12,2.14,'piano')*.64, -.14)
            for j, degree in enumerate([1,2,3]):
                add(x, start+(1+j*.48)*beat, voice(chord[degree],1.32,'piano')*.29, -.35)
            motif(x,start,beat,bar,0,.62)
        else:
            if name!='opening' or index>=3:
                accompaniment(x,start,beat,bar,5 if name=='lanternNight' else 0)
                motif(x,start,beat,bar,3 if index//4%2 else 4,.68)
            if name=='opening' or index%4 in (0,2):
                for k, key in enumerate(TUNE[bar]):
                    add(x, start+beat*[0,1.51,2.04][k], chime(key+12)*.53,.22)
            if name=='lanternNight' or index>=8:
                add(x,start+.04, note(CHORDS[HARMONY[bar]][2],2.0,'horn')*.25, -.09)
    return x


def effect(name):
    x = np.zeros((SR*2,2))
    if name=='band':
        for i,key in enumerate([62,69,74]):
            add(x, i*.31, note(key,.78,'horn')*.5)
        percussion(x,0,.58,'concert')
    elif name=='horn':
        for key in (38,45,50):
            add(x, .06, note(key,1.42,'horn')*.32)
    elif name=='construction':
        for i in range(6):
            t=seconds(.16)
            add(x, .18*i, (tone(116,t)+noise(t,350,1280)*.75)*exp(-17*t)*envelope(t,.004,.027))
    elif name in ('fishmarket','tunnel'):
        t=seconds(1.8)
        add(x,0,noise(t,62,436 if name=='tunnel' else 1370)*sin(pi*t/t[-1])**2*.35)
        if name=='fishmarket':
            for i in range(2):
                t=seconds(.26)
                add(x,.42+i*.31,tone(880,t,.9*sin(t*40))*sin(pi*t/t[-1])**2*.45)
    elif name=='bakery':
        t=seconds(1.37)
        add(x,.11,noise(t,540,2450)*sin(pi*t/t[-1])**2*.14)
        for i,key in enumerate([78,74]):
            add(x, i*.17, chime(key)*.52)
    else:
        melody = {'flowers':[79,83,86,90], 'glare':[86,90,93], 'landmark':[74,81]}[name]
        for i,key in enumerate(melody):
            add(x, i*.19, note(key,.98,'flute' if name=='flowers' else 'glass'))
    return x


def measure(blob, fmt):
    raw = ['-ar',str(SR),'-ac','2'] if fmt=='f32le' else []
    cmd = ['ffmpeg','-nostdin','-nostats','-hide_banner','-threads','1','-filter_threads','1',
           '-f',fmt,*raw,'-i','-','-af','ebur128=peak=true','-f','null','-']
    log = sp.run(cmd,input=blob,stderr=sp.PIPE,check=True).stderr.decode().split('Summary:')[-1]
    return tuple(float(re.search(key+r':\s+([-\d.]+)',log)[1]) for key in ('I','Peak'))


def compress(x, rate, bitrate):
    channels = 1 if x.ndim==1 else 2
    return sp.check_output(['ffmpeg','-v','error','-threads','1','-filter_threads','1','-f','f32le',
                            '-ac',str(channels),'-ar',str(SR),'-i','-','-ar',str(rate),
                            '-c:a','aac','-b:a',bitrate,'-f','adts','-'], input=x.astype('<f4').tobytes())


def make(name):
    render.rng = np.random.default_rng(int(hashlib.sha256(name.encode()).hexdigest()[:8],16))
    loop = name in MUSIC
    cue = name.startswith('cue-')
    x = score(name) if loop else effect(name[4:]) if cue else story(name)
    wet = x + np.roll(x[:,::-1], int(SR*.081), axis=0)*.105 + np.roll(x, int(SR*.15), axis=0)*.064
    if not loop:
        wet[:int(.04*SR)] = x[:int(.04*SR)]
    limit = .215
    wet = limit*np.tanh(wet/level(wet)*.057/limit)
    ramp = np.sin(np.linspace(0, pi/2, int(SR*.009)))**2
    wet[:len(ramp)] *= ramp[:,None]
    stop = ramp if loop else np.sin(np.linspace(0,pi/2, int(SR*.43)))**2
    wet[-len(stop):] *= stop[::-1,None]
    loudness, _ = measure(wet.astype('<f4').tobytes(),'f32le')
    target = -28 if cue else -23
    gain = 10**((target-loudness)/20)
    path = DEST/(name+'.m4a')
    sp.run(['ffmpeg','-v','error','-y','-threads','1','-filter_threads','1','-f','f32le','-ac','2',
            '-ar',str(SR),'-i','-','-ar','32000','-c:a','aac','-b:a','64k','-movflags','faststart',str(path)],
            input=(wet*gain).astype('<f4').tobytes(),check=True)
    print(f'{name:<22} {len(x)/SR:5.1f}s {path.stat().st_size:7} bytes',flush=True)


def calls(rider):
    rate, src = wavfile.read(OUT/(rider+'.wav'))
    assert rate==SR and src.ndim==1
    src = src.astype(float)/32768
    bank = bytearray()
    for mood, shape in enumerate([[1.06,.89,.77],[.97,.9,1.08],[1,1.02,.96],[1.04,1.21,1.32]]):
        for variant, factor in enumerate([.94,1.015,1.07,.985]):
            t = np.linspace(0,1,round(len(src)*1.7))
            speed = factor*np.interp(t*1.7,[0,.38,.82],shape)
            speed *= 1+.018*np.sin(2*pi*(4+variant)*t)
            amplitude = 1+(.045+.04*variant)*np.cos(2*pi*(variant+2)*t)
            positions = np.cumsum(speed)
            x = np.interp(positions,np.arange(len(src)),src,right=0)*amplitude
            x = x[:np.searchsorted(positions,len(src))]
            if mood==3:
                x = np.r_[x, np.zeros(1200), x[:len(x)//2]*.54]
                x[-1500:] *= np.linspace(1,0,1500)
            data = compress(x,24000,'48k')
            bank += struct.pack('<I',len(data)) + data
    (DEST/(rider+'.calls')).write_bytes(bank)
    print(f'{rider:22} {len(bank):7} bytes in 16 calls', flush=True)


if __name__=='__main__':
    names = MUSIC+list(THEMES)+['sting-'+v for v in VENUES]+['cue-'+v for v in CUES]
    if len(sys.argv)>1:
        names = sys.argv[1:]
    with futures.ProcessPoolExecutor(3) as pool:
        list(pool.map(make,names))
        if len(sys.argv)==1:
            list(pool.map(calls,RIDE))
    entries = {p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted(DEST.iterdir())
               if p.suffix in {'.calls','.m4a'}}
    (DEST/'manifest.json').write_text(json.dumps(entries,indent=2)+'\n')
