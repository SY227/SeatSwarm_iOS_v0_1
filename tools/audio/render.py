"""Render the original bus score and foley. Optional offline tool, independent of the Xcode build.

Run with Python 3, numpy and scipy. All sources are synthesized below.
One bar of the waltz is 45,000 samples. Both stems loop for 32 bars.
"""
from pathlib import Path
from math import pi
import numpy as np
from scipy import signal
from scipy.io import wavfile

OUT = Path(__file__).resolve().parents[2] / "app" / "Assets" / "Sound"
OUT.mkdir(exist_ok=True, parents=True)
SR = 24000
BEAT = 60 / 96
BAR = 3 * BEAT
N = round(SR * 32 * BAR)
rng = np.random.default_rng(87515)
sin, exp = np.sin, np.exp


def seconds(d):
    return np.arange(round(SR * d)) / SR


def pitch(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def tone(hz, t, phase=0):
    return sin(phase + 2 * pi * hz * t)


def oscillator(hz):
    return sin((2 * pi / SR) * np.cumsum(hz))


def level(x):
    return np.sqrt(np.mean(x * x))


def envelope(t, a, release):
    return (1 - exp(-t / a)) * (1 - exp((t - t[-1]) / release))


def noise(t, lo, hi):
    filt = signal.butter(2, [lo, hi], 'bandpass', fs=SR, output='sos')
    x = signal.sosfilt(filt, rng.normal(size=t.size))
    return x / max(level(x), 1.e-9)


def add(track, at, x, pan=0):
    i = round(SR * at)
    if track.ndim == 1:
        n = min(x.size, track.shape[0] - i)
        track[i:i+n] += x[:n]
        return
    # Wrap tails onto the downbeat, including reverberation and pickup notes.
    i %= track.shape[0]
    x = x[:, None] * np.sqrt([1 - pan, 1 + pan])
    n = min(x.shape[0], track.shape[0] - i)
    track[i:i+n] += x[:n]
    if x.shape[0] > n:
        track[:x.shape[0]-n] += x[n:]


def room(track):
    for i in range(2):
        t = seconds(1.42)
        ir = noise(t, 175, 4000) * exp(-t * 5.4) * (1 - exp(-t * 26))
        ir *= 0.155 / np.linalg.norm(ir)
        wet = signal.fftconvolve(track[:, i], ir)
        wet[:ir.size-1] += wet[N:]
        track[:, i] += wet[:N]
    return track


def save(name, track, db, peak):
    track = track * (10 ** (db / 20) / level(track))
    track = peak * np.tanh(track / peak)
    print(f'{name:12} {len(track)/SR:6.2f}s   {20*np.log10(level(track)):5.1f} dB rms   '
          f'{20*np.log10(np.max(np.abs(track))):5.1f} dB peak')
    wavfile.write(OUT / (name + '.wav'), SR, np.rint(track * 32767).astype('<i2'))


def felt(key, sustain=1., nylon=False):
    # Slightly detuned string pairs and a short, soft hammer.
    t = seconds(3.25 * sustain)
    hz = pitch(key + rng.uniform(-.024, .024))
    x = 0
    gains = [1, .43, .27, .104, .075, .044, .023] if nylon else [1, .33, .11, .062, .028, .015]
    for k, gain in enumerate(gains, 1):
        f = hz * k * np.sqrt(1 + .000082 * k ** 2)
        x += gain * exp(-t * (2.15 + .71 * k) / sustain) * (
            .67 * tone(f, t) + .33 * tone(f * 1.0018, t, k * .16))
    x += .035 * exp(-t / .012) * noise(t, 720, 3150)
    return x * envelope(t, .003 if nylon else .007, .043)


def chime(key):
    t = seconds(1.8)
    f = pitch(key)
    x = sum(g * tone(f*k, t) * exp(-t * (2.65 + k * .54))
            for k, g in [(1, 1), (2.008, .115), (4.048, .089), (5.33, .032)])
    return x * envelope(t, .0032, .09)


def reed(key, length):
    t = seconds(length * BEAT + .16)
    f = pitch(key) * (1 + .0037 * tone(4.9, t) * (1 - exp(-t * 6)) - .012 * exp(-t * 16))
    wave = oscillator(f) + .125 * oscillator(3 * f) + .038 * oscillator(2 * f)
    return (wave + .018 * noise(t, 670, 2850)) * envelope(t, .072, .14) * (
        .94 + .032 * tone(5.1, t)) * exp(-t * .68)


# Voicings in D major. Bass, guide tones, colour tones.
CHORDS = [
    (38, 54, 57, 61, 64), (37, 52, 57, 59, 64), (35, 50, 54, 57, 61), (33, 52, 54, 57, 61),
    (31, 50, 54, 59, 62), (30, 50, 57, 61, 62), (40, 55, 59, 62, 66), (33, 52, 55, 59, 61),
    (38, 54, 57, 61, 64), (37, 52, 57, 59, 64), (35, 50, 54, 57, 61), (33, 52, 54, 57, 61),
    (31, 50, 54, 59, 62), (30, 50, 57, 61, 62), (40, 55, 59, 62, 66), (33, 52, 55, 57, 61),
    (31, 50, 54, 59, 62), (33, 52, 55, 59, 61), (30, 52, 57, 61, 64), (35, 50, 54, 57, 61),
    (40, 55, 59, 62, 66), (33, 52, 55, 57, 61), (38, 54, 57, 61, 64), (36, 52, 55, 59, 62),
    (31, 50, 54, 59, 62), (33, 52, 57, 59, 62), (30, 52, 57, 61, 64), (35, 50, 54, 57, 61),
    (40, 55, 59, 62, 66), (33, 52, 55, 57, 61), (38, 54, 57, 59, 64), (33, 52, 57, 59, 62)
]


def bed_and_harmony():
    bed, sun = (np.zeros((N, 2)) for _ in range(2))
    chords = CHORDS
    # A window-seat tune. Leave conversational gaps for the cast.
    tune = [
        [(0, 69), (1.52, 73), (2, 76)], [(0, 71), (2, 69)], [(0, 66)], [],
        [(0, 67), (1.52, 71), (2, 74)], [(0, 69)], [(1, 66), (2, 64)], [],
        [(0, 69), (1.52, 73), (2, 76)], [(0, 71), (1, 73), (2.5, 69)], [(0, 66)], [],
        [(0, 71), (1.5, 74), (2, 79)], [(0, 78)], [(0, 76), (1.5, 71)], [(0, 69)],
        [], [(2, 73)], [(0, 76), (1.5, 73), (2, 69)], [(0, 66)],
        [(1.5, 67), (2, 71)], [(0, 69), (1.5, 67), (2, 64)], [(0, 66)], [],
        [(0, 67), (1.52, 71), (2, 74)], [(0, 76)], [(0, 73), (2, 69)], [(0, 66)],
        [(1, 64), (2, 67)], [(0, 69), (2, 73)], [(0, 74)], []
    ]
    for i, chord in enumerate(chords):
        at = i * BAR
        gain = [.82, .74, .69, .6, .8, .71, .63, .53][i % 8]
        add(bed, at, felt(chord[0], 1.8, True) * gain, -.02)
        # Plucked arpeggios against a light, swung pulse.
        for pos, idx in [(0.024, 1), (.56, 2), (1., 3), (1.55, 4), (2., 2), (2.55, 3)]:
            if (i % 8 == 7 and pos > 1.0) or ((i + idx) % 5 == 1 and pos > 1.4):
                continue
            strength = .54 if abs(pos - round(pos)) < .07 else .35
            add(bed, at + BEAT * pos + rng.normal() * .006,
                felt(chord[idx], 1.31, True) * strength * rng.uniform(.91, 1.09), -.31)
        for pos, key in tune[i]:
            add(bed, at + pos * BEAT + .009, felt(key, 1.61) * .68, .22)
            if pos == 0 and i % 4 in (0, 2):
                add(sun, at + .015, chime(key + 12) * .175, -.18)
        for j, idx in enumerate([1, 2, 3]):
            add(sun, at + .025 * j, reed(chord[idx], 2.72) * .28, -.27 + .3 * j)
        if i % 4 in (1, 3):
            for j, idx in enumerate([3, 4, 2]):
                add(sun, at + BEAT * [1, 1.55, 2][j], felt(chord[idx]+12, 1.48) * .38, .38)
        if i % 8 not in (3, 7):
            for pos in (1.02, 2.03):
                t = seconds(.28)
                brush = noise(t, 780, 4300) * envelope(t, .015, .028) * exp(-t * 17)
                add(bed, at + pos * BEAT, brush * .035, .19)
                knock = tone(215 * (1 + .09 * exp(-t * 44)), t) * exp(-t * 21)
                add(bed, at + pos * BEAT, knock * .14 * envelope(t,.003,.01), -.22)
    # Air through a window, tires on asphalt, a two-note motor and suspension.
    road = np.zeros_like(bed)
    t = seconds(N / SR)
    engine = tone(73.41667, t, .7 * tone(9/60, t)) + .36 * tone(146.83333, t, 1.4 * tone(9/60, t))
    for ch in (0, 1):
        tail = round(.16 * SR)
        span = np.empty(N + tail)
        raw = noise(span, 65, 430) + noise(span, 450, 2950) * .16
        tire = raw[:N]
        mix = np.linspace(0, pi / 2, tail)
        tire[:tail] = tire[:tail] * sin(mix) + raw[N:] * np.cos(mix)
        road[:, ch] = .09 * tire * (1 + .23 * tone(5/60, t, ch*.45) + .13 * tone(13/60, t))
        road[:, ch] += .078 * engine * (1 + .18 * tone(3/60, t))
    for at in (6.75, 15.1, 25.2, 38.7, 49.75, 57.5):
        t = seconds(.35)
        for j in (0., .235):
            add(road, at+j, noise(t, 68, 185) * .36 * envelope(t, .008, .04) * exp(-t*14), .2)
    save('journey', room(bed) + road, -24, .32)
    save('sunshine', room(sun), -29, .22)


def foley():
    def finish(name, x, db=-21, peak=.32):
        # Dry sound plus two early cabin reflections.
        y = np.zeros(len(x) + round(.1 * SR))
        add(y, 0, x)
        add(y, .032, x * .086)
        add(y, .076, x * .047)
        save(name, y, db, peak)

    def chirp(d, pitches, harmonics, attack, air=.017, trill=0):
        t = seconds(d)
        f = np.interp(t, np.linspace(0, d, len(pitches)), pitches) * (1 + trill * tone(7.3, t))
        v = sum(a * oscillator(f*k) for k, a in enumerate(harmonics, 1))
        return (v + noise(t, 720, 4100)*air) * envelope(t, attack, .074) * sin(pi*t/d)**.52

    t = seconds(.25)
    x = noise(t, 650, 3400) * .055 * exp(-t * 26)
    x += oscillator(475 + 245 * (1 - exp(-t * 24))) * exp(-t * 26)
    finish('lift', x * envelope(t, .0025, .02), -26, .19)
    t = seconds(.43)
    x = noise(t, 260, 1250) * .127 * exp(-t * 20)
    x += oscillator(145 + 55 * exp(-t*48)) * exp(-t * 19)
    x += .55 * tone(440, t) * exp(-t*12) + .23 * tone(659.25, t) * exp(-t*18)
    finish('land', x * envelope(t, .0035, .039), -23, .25)
    x = np.zeros(round(SR * 1.42))
    t = seconds(.76)
    add(x, .035, noise(t, 680, 2690) * envelope(t, .064, .141) * .134)
    for at in (.0, .67):
        t = seconds(.31)
        add(x, at, (noise(t, 160, 560) * .35 + tone(124, t)) * envelope(t, .004, .018) * exp(-t*13))
    add(x, .8, .27 * chirp(.51, [439, 443, 440], [1, .12], .008))
    finish('door', x, -23, .26)
    t = seconds(1.86)
    x = noise(t, 230, 1680) * sin(pi*t/t[-1])**2
    x += .14 * noise(t, 1430, 3600) * sin(3*pi*t/t[-1])**2
    finish('breeze', x, -32, .22)
    x = np.zeros(round(SR*2.42))
    for key, at in [(69,0), (74,.14), (78,.29), (81,.48)]:
        add(x, at, chime(key))
    finish('happy', x, -24, .25)
    finish('cat', chirp(.65, [470,610,558,463,350], [1,.52,.35,.17,.063], .085, .065, .012))
    x = np.zeros(round(SR*1.02))
    add(x,0, chirp(.26, [370,431,385], [1,.147], .052))
    add(x,.32, chirp(.67, [383,408,398,334], [1,.099], .051, .025,.006))
    finish('owl', x)
    x = np.zeros(round(SR*.66))
    for at, key in [(0, 997), (.18, 1206), (.38, 912)]:
        add(x, at, chirp(.205, [key, key*1.25, key*.68], [1,.32,.067], .017,.049,.036))
    finish('parrot', x,-25)
    t = seconds(.53)
    x = noise(t, 260, 1230) * exp(-6*t) + .48 * oscillator(207 + 240*exp(-t*9)) * exp(-t * 8)
    finish('skunk', x * envelope(t,.044,.054), -25)
    x = np.zeros(round(SR*.52))
    for at in (.0,.178):
        t = seconds(.221)
        add(x, at, (noise(t, 940, 4200) + .39 * oscillator(1340 - 1200*t)) * envelope(t,.022,.032) * exp(-t*20))
    finish('bunny', x,-29)
    x = np.zeros(round(SR*.58))
    for at, key in [(0, 1592), (.234, 1340)]:
        add(x, at, chirp(.24, [key, key*1.27, key*.82], [1,.124],.016,.03,.008))
    finish('duckling', x,-26)
    x = np.zeros(round(SR*.65))
    for at, g in [(0, 1), (.291, .71)]:
        add(x, at, g * chirp(.304, [285,413,328,273],[.61,1,.74,.37,.21,.16,.09],.032,.117,.043))
    finish('parentDuck',x,-23)
    finish('dog', chirp(.68, [347,513,546,518,480,349], [1,.36,.23,.116,.089],.15,.055,.026),-23)


def verify():
    loops, peaks = [], []
    names = "journey sunshine cat owl parrot skunk bunny duckling parentDuck dog lift land door happy breeze"
    for name in names.split():
        path = OUT / (name + '.wav')
        rate, data = wavfile.read(path)
        assert rate == SR and data.dtype == np.int16
        x = data / 32768
        assert abs(x).max() < .34 and x.std() > .01, path.name
        if data.ndim == 2:
            assert data.shape == (N, 2)
            seam = np.abs(x[0] - x[-1])
            rms = np.sqrt(np.mean(np.diff(x, axis=0)**2, axis=0))
            assert np.all(seam < 3*rms), (path.name, seam, rms)
            loops.append(x)
        else:
            assert x[0] == 0 and x[-1] == 0, path.name
            peaks.append(abs(x).max())
    assert len(loops) == 2 and len(peaks) == 13
    bound = abs(sum(loops)).max() * .82 + sum(sorted(peaks)[-2:]) * .85
    assert bound < .95
    print(f'Mix peak bound {20*np.log10(bound):.1f} dBFS')


if __name__ == '__main__':
    bed_and_harmony()
    foley()
    verify()
