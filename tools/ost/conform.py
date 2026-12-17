"""Rebuild the isolated C1 listening set from the original MP3s.

Use Python 3.11+, NumPy and ffmpeg/ffprobe. No app files are written.
The target grid describes edit positions. The onset analysis is an estimate,
not evidence of quarter-note alignment, meter, pitch order or a listening pass.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import csv
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import tempfile

import numpy as np
from sting_cut import RATE, EDGE_MS, offsets, cut, ramp

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / 'assets/ost-v2'
INPUT = ASSETS / 'input'
V2 = ASSETS / 'v2'
RECIPES = ROOT / 'docs/ost/integration/recipes.json'
CATALOG = json.loads((ROOT / 'docs/evidence/ost-v2/music-before.json').read_text())
ENTRY = offsets()
# Proposed edit settings, chosen before audition. All joins end on the target grid.
XFADE_MS = 80
CUTOFF = 10 ** (-50/20)  # active 10 ms stereo RMS for selecting phrase extensions


def check(ok, why):
    if not ok:
        raise ValueError(why)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def ff(*args, payload=None, meter=False):
    p = subprocess.run(['ffmpeg', '-v', 'info' if meter else 'error', '-y', '-nostats',
                        '-hide_banner', '-threads', '1', '-filter_threads', '1', *args],
                       input=payload, capture_output=True)
    if p.returncode:
        raise ValueError(p.stderr.decode(errors='replace')[-900:])
    return p.stderr.decode() if meter else p.stdout


def decode(path):
    pcm = ff('-i', path, '-ar', str(RATE), '-ac', '2', '-f', 'f32le', '-')
    return np.frombuffer(pcm, dtype='<f4').reshape(-1, 2).copy()


def rms_db(x):
    return round(10 * math.log10(max(1e-12, np.mean(x*x))), 3)


def levels(path):
    log = ff('-i', path, '-af', 'ebur128=peak=true', '-f', 'null', '-', meter=True)
    end = log.split('Summary:')[-1]
    return tuple(float(re.search(name+r':\s+([-\d.]+)', end)[1]) for name in ('I', 'Peak'))


def clock(samples, target):
    """Estimate a pulse near target using spectral flux, then fold on the target 3/4 grid.

    Proposed analysis settings: 8 kHz 32 ms Hann windows, 5 ms hop. Search the
    strongest onset spectrum peak within 8% of the requested tempo. Phase uses
    onset energy folded into a bar, smoothed over 30 ms. It can pick a pickup,
    an offbeat or the wrong beat in sparse music. Preserve all played material.
    """
    mono = samples.reshape(-1, 4, 2).mean(axis=(1, 2))
    frames = np.lib.stride_tricks.sliding_window_view(mono, 256)[::40]
    power = np.abs(np.fft.rfft(frames * np.hanning(256).astype('f'), axis=1))
    flux = np.maximum(np.diff(np.log1p(50*power), axis=0), 0).mean(axis=1)
    centered = (flux-flux.mean()) * np.hanning(len(flux))
    b = np.abs(np.fft.rfft(centered, 131072))
    freq = np.fft.rfftfreq(131072, 1/200) * 60
    window = np.flatnonzero(abs(freq-target) <= target * .08)
    index = window[np.argmax(b[window])]
    overall = b[(freq >= 45) & (freq <= 245)].max()
    period = round(3*60/target*200)
    acc = np.bincount((np.arange(len(flux))+3) % period, weights=flux, minlength=period)
    folded = sum(np.roll(acc, i) * np.exp(-.5*(i/6)**2) for i in range(-18, 19))
    return dict(detected_bpm=round(float(freq[index]), 3),
                grid_offset_s=float(np.argmax(folded))/200,
                onset_ratio=round(float(b[index]/max(overall, 1e-12)), 4),
                grid_note='Estimated accent phase after trim. Check downbeat and tempo at LT-10.')


def last_sound(samples):
    n = RATE//100
    cuts = samples[:len(samples)//n*n].reshape(-1, n*2)
    active = np.flatnonzero((cuts*cuts).mean(axis=1) > CUTOFF**2)
    check(len(active), 'No active audio')
    return (int(active[-1])+1)*n


def extend(x, bars, first, bar):
    """Choose a phrase with a low-risk return. Leave the quoted pair intact.

    For B = cut boundary, return to A = B - phrase length, then let the take
    continue normally. Overlap the last 80 ms before B with the original
    80 ms before A. The extension adds exactly B-A samples.
    """
    radius = round(XFADE_MS * RATE / 1000)
    def context(i):
        v = x[i-radius:i].mean(axis=1)
        p = np.abs(np.fft.rfft(v*np.hanning(len(v))))
        return np.sqrt(p / max(p.sum(), 1e-12)), rms_db(v)
    choices = []
    for a in range(first, len(x)-bars*bar-bar, bar):
        b = a+bars*bar
        p, l = context(a)
        q, r = context(b)
        # Minimize spectral dissimilarity and RMS mismatch. Slightly prefer
        # quieter returns in the later part of the take.
        score = 1-float(p@q)+abs(l-r)/40+(l+r)/350+(1-b/len(x))*.10
        choices.append((score, a, b))
    check(choices, 'No repeat boundary away from the two-bar quote')
    _, a, b = min(choices)
    w = np.linspace(0, np.pi/2, radius)[:, None]
    blend = x[b-radius:b]*np.cos(w) + x[a-radius:a]*np.sin(w)
    y = np.concatenate((x[:b-radius], blend.astype('f'), x[a:]))
    return y, dict(from_s=a/RATE, to_s=b/RATE, bars=bars, crossfade_ms=XFADE_MS)


def edit(source, row):
    bpm = int(row['target_bpm'])
    bar = round(RATE*180/bpm)
    n = round(RATE*float(row['target_s']))
    check(n % bar == 0, 'Non-integral bar count')
    trim = round(RATE*float(row['trim_lead_ms'])/1000)
    x = source[trim:]
    meta = clock(x, bpm)
    end = last_sound(x)
    repeat = None
    # Add the smallest number of complete bars that reaches the last bar.
    # A longer extension uses an even number of bars for call and response.
    bars = max(0, math.ceil((n-bar-end)/bar))
    if bars > 1:
        bars += bars % 2
    if bars:
        name = Path(row['game_file']).stem
        first = ENTRY[name[6:]]+6 if name.startswith('color-') else 16
        x, repeat = extend(x, bars, first*RATE, bar)
    pad = max(0, n-len(x))
    check(pad < bar, 'Padding outside the final bar')
    back = max(0, len(x)-n)
    if pad:
        x = np.pad(x, ((0, pad), (0, 0)))
    x = x[:n].copy()
    # Fade from the downbeat of the final bar, while retaining played notes.
    # End the fade before the source boundary when the last bar needs padding.
    fade_stop = n-pad
    fade = fade_stop-(n-bar)
    check(fade>0, 'No material in final bar')
    x[n-bar:fade_stop] *= np.cos(np.linspace(0, np.pi/2, fade))[:, None]
    ramp(x)
    check(last_sound(x) >= n-bar, 'Tail is silent for longer than one bar')
    meta.update(trim_s=trim/RATE, trim_end_s=back/RATE, pad_s=pad/RATE,
                repeat=repeat, fade_ms=round(fade*1000/RATE, 4), edge_ms=EDGE_MS,
                target_bpm=bpm, target_bars=n//bar, target_s=n/RATE,
                source_frames=len(source), frames=n, rate_hz=RATE, first_bar_s=0,
                pitch_shift=0, tempo_change=0)
    return x, meta


def measured_format(path, frames):
    probe = subprocess.check_output(['ffprobe','-v','error','-select_streams','a:0',
                                     '-show_streams','-of','json',str(path)])
    s = json.loads(probe)['streams'][0]
    check(s['codec_name']=='aac' and int(s['sample_rate'])==RATE and s['channels']==2,
          f'Format {path.name}')
    check(abs(float(s['duration'])*RATE-frames) <= 1, f'Presentation {path.name}')
    check(abs(int(s['bit_rate'])-64000) <= 6400, f'Bitrate {path.name} {s["bit_rate"]}')


def render(x, dest, master, target):
    """One final lossy encode from the FLAC master. Previews measure encoder gain."""
    def write(gain):
        floats = x * (10**(gain/20))
        check(float(np.max(np.abs(floats))) < .99999, f'PCM clipping {master.name}')
        ff('-f', 'f32le', '-ar', str(RATE), '-ac', '2', '-i', '-',
           '-c:a', 'flac', '-sample_fmt', 's32', '-bits_per_raw_sample', '24',
           '-compression_level', '5', '-map_metadata', '-1', master,
           payload=floats.astype('<f4', copy=False).tobytes())
    write(0.0)
    current, _ = levels(master)
    gain = round(target-current, 2)
    for _ in range(3):
        write(gain)
        ff('-i', master, '-c:a', 'aac', '-b:a', '64k', '-ar', str(RATE), '-ac', '2',
           '-map_metadata', '-1', '-movflags', '+faststart', dest)
        actual, peak = levels(dest)
        if abs(actual-target)<.15 and peak<=-6:
            break
        gain = round(gain+min(target-actual, -6.1-peak), 2)
    check(abs(actual-target)<=1 and abs(actual+23)<=1 and peak<=-6, f'Level {dest.name}')
    measured_format(dest, len(x))
    test = decode(dest)
    check(len(x) <= len(test) <= len(x)+1024, f'AAC clock {dest.name}')
    check(np.max(np.abs(test))<1, f'Clipping {dest.name}')
    if len(x)>RATE*4:
        check(rms_db(test[len(x)-96:len(x)])<=-45, f'Edge {dest.name}')
    return dict(gain_db=gain, target_lufs=target, lufs=actual, true_peak_dbtp=peak,
                master_sha256=digest(master), aac_sha256=digest(dest))


def verify_quote(lead, sting, offset):
    def excerpt(name, t):
        pcm=ff('-ss', str(t), '-i', name, '-t', '3.6', '-ac', '1', '-ar', '8000',
               '-f', 's16le', '-')
        return np.frombuffer(pcm,dtype='<i2').astype(float)
    a, b = excerpt(lead, offset), excerpt(sting, 0)
    corr = np.sum(a*b) / math.sqrt(np.sum(a*a)*np.sum(b*b))
    check(corr>.6, f'Quote {sting.name}')
    return round(float(corr), 6)


def produce(row, staging, targets):
    number, filename = row['cue_id'], row['game_file']
    source = INPUT / 'originals' / f'{number}_{Path(filename).stem}.mp3'
    x, meta = edit(decode(source), row)
    lead = staging / filename
    master = staging / 'masters' / lead.with_suffix('.flac').name
    meta.update(render(x, lead, master, targets[filename]))
    meta.update(source=source.name, original_mp3_sha256=digest(source))
    rpt = meta['repeat']
    operation = f"repeat {rpt['from_s']:g}–{rpt['to_s']:g} s, " if rpt else ''
    tail = f"pad {meta['pad_s']:g} s" if meta['pad_s'] else f"trim tail {meta['trim_end_s']:g} s"
    meta['summary'] = (f"Trim {meta['trim_s']:g} s, {operation}{tail}, fade last bar, "
                       f"{meta['gain_db']:+.1f} dB.")
    pair = {number:meta}
    if filename.startswith('color-'):
        sid = f'{int(number)+1:02}'
        venue = lead.stem[6:]
        start = ENTRY[venue]
        out = staging / ('sting-'+venue+'.m4a')
        flac = staging / 'masters' / out.with_suffix('.flac').name
        y = cut(decode(master), start)
        recipe = render(y, out, flac, targets[out.name])
        tail = decode(out)[int(2.8*RATE):4*RATE]
        recipe.update(parent=number, parent_master_sha256=digest(master), offset_s=start,
                      trim_s=start, repeat=None, fade_ms=EDGE_MS, edge_ms=EDGE_MS,
                      gain_db=recipe['gain_db'], detected_bpm=meta['detected_bpm'],
                      grid_offset_s=meta['grid_offset_s'], target_s=4, target_bars=2,
                      target_bpm=90, rate_hz=RATE, frames=4*RATE, source=master.name,
                      quote_corr=verify_quote(lead, out, start), tail_start_s=2.8,
                      tail_rms_dbfs=rms_db(tail), pitch_shift=0, tempo_change=0,
                      summary=(f"Cut {start}–{start+4} s from {number}, 9 ms edges, "
                               f"{recipe['gain_db']:+.1f} dB. Preserve the 2.80–4.00 s tail."))
        pair[sid]=recipe
    print(number, meta['summary'], flush=True)
    return pair


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--jobs',type=int,default=3)
    args=parser.parse_args()
    rows=list(csv.DictReader((INPUT / 'measurements.csv').read_text().splitlines()))
    check(len(rows)==16 and len({r['cue_id'] for r in rows})==16, 'Keeper inventory')
    targets = {}
    for line in csv.DictReader((ROOT / 'docs/evidence/ost-v2/acceptance-before.csv').read_text().splitlines()):
        if line['cue'] in CATALOG:
            targets[Path(line['file']).name]=float(line['lufs'])
    for r in rows:
        entry = CATALOG[r['cue_id']]
        check('Drive/'+r['game_file']==entry['file'] and entry['bpm']==int(r['target_bpm'])
              and entry['bars']*180/entry['bpm']==float(r['target_s']), 'Input mapping')
    with tempfile.TemporaryDirectory() as tmp:
        out=Path(tmp)
        (out/'masters').mkdir()
        recipes={}
        with ThreadPoolExecutor(max_workers=args.jobs) as pool:
            for pair in pool.map(lambda r: produce(r, out, targets), rows):
                recipes.update(pair)
        check(set(recipes)==set(CATALOG), 'Output catalog')
        for n, slot in CATALOG.items():
            f=out/Path(slot['file']).name
            check(digest(f)==recipes[n]['aac_sha256'], 'AAC digest mismatch')
        # Only publish after every edit and all six decoded quote checks pass.
        import shutil
        V2.mkdir(parents=True,exist_ok=True)
        (V2/'masters').mkdir(exist_ok=True)
        for path in sorted(out.rglob('*')):
            if path.is_file():
                shutil.copyfile(path,V2/path.relative_to(out))
        RECIPES.parent.mkdir(parents=True,exist_ok=True)
        RECIPES.write_text(json.dumps(recipes,sort_keys=True,indent=2,ensure_ascii=False)+'\n')
        print('C1: 16 MP3 edits, 6 stings, 22 AAC files and lossless masters. No app changes.')


if __name__=='__main__':
    main()
