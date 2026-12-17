"""D50. Measure pitch-class energy and estimate major/minor key from the whole file.

Uses one fixed CQT and key profile for every baseline, keeper, edit and sting.
The caller calibrates against the matched 16 Build 6 tracks, excluding stings.
"""
import argparse
from functools import lru_cache
import json
from pathlib import Path
import subprocess

import numpy as np
from scipy.fft import rfft

RATE = 11025
HOP = 512
BINS = 36
OCTAVES = 7
D_MAJOR = [2, 4, 6, 7, 9, 11, 1]
NOTES = 'C C# D D# E F F# G G# A A# B'.split()
# Krumhansl–Kessler pitch-class profiles in chromatic order, tonic first.
PROFILES = {
    'major': [6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88],
    'minor': [6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17],
}


@lru_cache(maxsize=1)
def _filters():
    # Analyze the highest octave at full rate and reuse its filters after
    # downsampling for each lower octave. The third-bin on each side of the
    # central frequency joins its nearest semitone during octave folding.
    frequencies = 440 * 2 ** ((96-69)/12 + np.arange(BINS)/BINS)
    ratio = 2 ** (2/BINS)
    lengths = RATE / (frequencies * ((ratio-1)/(ratio+1)))
    n = 1 << int(np.ceil(np.log2(lengths.max())))
    t = np.arange(n) - n//2
    basis = []
    for frequency, length in zip(frequencies, lengths):
        cosine = (1 + np.cos(2*np.pi*t/length)) * (np.abs(t) <= length/2)
        wave = cosine * np.exp(2j*np.pi*t*frequency/RATE)
        basis.append(np.fft.fft(wave)[:n//2+1] / (np.sqrt(length)*n))
    kernels = np.asarray(basis)
    keep = np.any(np.abs(kernels) > .001*np.abs(kernels).max(axis=1, keepdims=True), axis=0)
    # Hamming-windowed low-pass FIR for decimation by two.
    fir = np.sinc(.47*np.arange(-24, 25))*np.hamming(49)
    return n, kernels[:, keep].astype(np.complex64), keep, (fir/fir.sum()).astype(np.float32)


def _chroma(samples):
    n, basis, keep, fir = _filters()
    count = 1 + len(samples)//HOP
    folded = np.zeros((count, BINS), dtype=np.float64)
    for octave in range(OCTAVES):
        hop = HOP >> octave
        frames = np.lib.stride_tricks.sliding_window_view(np.pad(samples, n//2), n)[::hop][:count]
        spectrum = rfft(frames, axis=1, workers=1)[:, keep]
        coeff = np.einsum('tf,nf->tn', spectrum, basis)
        folded += np.abs(coeff) * np.sqrt(2**octave)
        if octave + 1 < OCTAVES:
            samples = np.convolve(samples, fir, mode='same')[::2]
    chroma = np.roll(folded, 1, axis=1).reshape(count, 12, 3).sum(axis=2)
    return (chroma / np.maximum(chroma.max(axis=1, keepdims=True), 1e-8)).sum(axis=0)


def analyze(path: Path) -> dict:
    """Return the strongest key, D-major share and D-major profile correlation."""
    raw = subprocess.check_output(['ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-threads', '1',
                                   '-i', str(path), '-map', '0:a:0', '-ac', '1',
                                   '-ar', str(RATE), '-f', 'f32le', '-'])
    audio = np.frombuffer(raw, dtype='<f4')
    if len(audio) < RATE//2 or not np.all(np.isfinite(audio)) or np.max(np.abs(audio)) < 1e-7:
        raise ValueError(f'No usable audio for key measurement in {path}')
    pitches = _chroma(audio)
    centered = pitches - pitches.mean()
    if not np.isfinite(pitches).all() or np.linalg.norm(centered) < 1e-8:
        raise ValueError(f'No pitch contrast in {path}')
    centered /= np.linalg.norm(centered)
    correlations = {}
    for mode, profile in PROFILES.items():
        template = np.asarray(profile) - np.mean(profile)
        template /= np.linalg.norm(template)
        for i, root in enumerate(NOTES):
            correlations[f'{root} {mode}'] = float(np.dot(centered, np.roll(template, i)))
    return dict(key=max(correlations, key=correlations.get),
                share=round(float(pitches[D_MAJOR].sum()/pitches.sum()), 5),
                dmajor_corr=round(correlations['D major'], 5))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('files', type=Path, nargs='+')
    for file in parser.parse_args().files:
        print(json.dumps({'file': str(file), **analyze(file)}))
