"""Compare rendered v2 music, fade and duck envelopes. No hardware claims."""
import hashlib
import json
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BUS = 'app/Audio/BusAudio.swift'
SOUND = ROOT / 'app/Assets/Sound'
V2 = ROOT / 'assets/ost-v2/v2'
FS = 32000
sys.path.insert(0, str(ROOT/'tools/audio'))
from drive_check import samples, verify_phrases

def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def parameters(label):
    """Extract control values from actual patched source in an isolated tree."""
    for name, value in {
        BUS: '766b8807690bf8bfd18ee4ab4f60b1cbf6cf147fc665e883868bc969ecbe6a13',
        'app/Audio/AudioPolicy.swift': '577ad002eaf5ba1b46e3cd430931aa5feea42a3ed0a79b6ac4a20423351c506c',
        'flow/VoiceAllocator.swift': 'cb28422699a09a0f2ff53745db83621775f71aa4bfebd0175cea26ee9af515be',
        'tuning/default.json': '7bb02151804e30f5bf177383a11d9203008f1e0219bc4d11c4e237dcbd6ea37f',
    }.items():
        if digest(ROOT/name) != value:
            raise ValueError('Update scoring model for changed ' + name)
    with tempfile.TemporaryDirectory() as td:
        target = Path(td)/BUS
        target.parent.mkdir(parents=True)
        target.write_bytes((ROOT/BUS).read_bytes())
        if label != 'A':
            patch = HERE/f'{label}.patch'
            subprocess.run(['git', 'apply', '--whitespace=error-all', patch], cwd=td, check=True)
        source = target.read_text()
        fade = float(re.search(r'previous.setVolume\(0, fadeDuration: ([\d.]+)\)', source)[1])
        assert f'mix(fade: {fade:.2f})' in source
        focus = re.search(r'mixer.attenuation - \(focus \? (\d+) : 0\)', source)
        reduction = json.loads((ROOT/'tuning/default.json').read_bytes())['duckDb']
        emphasized = reduction - (int(focus[1]) if focus else 0)
        if label != 'A':
            subprocess.run(['git', 'apply', '-R', patch], cwd=td, check=True)
        assert target.read_bytes() == (ROOT/BUS).read_bytes()
        return fade, reduction, emphasized


def pcm(path, seconds=None):
    bank = isinstance(path, bytes)
    source = ['-f', 'aac', '-i', '-'] if bank else ['-i', path]
    channels = 1 if bank or str(path).endswith('.wav') else 2
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-xerror', '-threads', '1',
                                   '-filter_threads', '1', *source, '-ar', str(FS),
                                   '-ac', str(channels), '-f', 'f32le', '-'], input=path if bank else None)
    data = np.frombuffer(raw, '<f4').reshape(-1, channels)
    if seconds:
        data = data[:seconds*FS]
        assert len(data) == seconds*FS
    assert np.isfinite(data).all()
    return data


def meter(data):
    command = ['ffmpeg', '-hide_banner', '-nostats', '-filter_threads', '1',
               '-f', 'f32le', '-ac', '2', '-ar', str(FS), '-i', '-',
               '-af', 'ebur128=peak=true:framelog=verbose', '-f', 'null', '-']
    logs = subprocess.run(command, input=data.astype('<f4').tobytes(),
                          stderr=subprocess.PIPE, check=True).stderr.decode()
    summary = logs.split('Summary:')[-1]
    return tuple(float(re.search(field+r':\s+([-\d.]+)', summary)[1]) for field in ['I', 'Peak'])


def db(x):
    return 10*math.log10(max(1e-12, np.mean(x*x, dtype=np.float64)))


def gains(share, mood='calm', duck=0, variation=0):
    # StemMix across three successive laps. The fourth gain belongs to the cadence.
    extra, warmth = {'calm': (0, 0), 'ripple': (.11, .05), 'finale': (-.08, .16)}[mood]
    lead = np.clip((.42, .61, .28)[variation%3]+extra, 0, .72)
    joy = np.clip(.48*share+warmth, 0, .64)
    sting = .52 if mood == 'finale' else 0.
    gain = 10**(duck/20)
    bed = math.sqrt(1-sting**2)*gain
    result = np.array([math.sqrt(1-lead**2-joy**2)*bed, lead*bed, joy*bed, sting*gain])
    assert np.all((result >= 0) & (result <= gain))
    assert abs(result @ result - gain**2) < .000001
    return result


def cross(before, after, fade):
    # Compare the outgoing and incoming music for 700 ms after the select command.
    n = round(FS*.7)
    t = np.arange(n)[:, None]/FS
    delayed = np.zeros_like(t*before[:n])
    latency = round(.06*FS)
    delayed[latency:] = after[:n-latency]
    signal = before[:n]*np.clip(1-t/fade, 0, 1) + delayed*np.clip((t-.06)/fade, 0, 1)
    bins = np.array([db(x) for x in np.split(signal, 14)])
    return min(bins), max(abs(np.diff(bins)))


def trajectory(stems, sting, cues, reduction, focus, finale):
    """Measure changes in music gain at controlled cue onset and recovery."""
    n = 9*FS
    levels = np.tile(gains(.5), (n, 1))

    def ramp(start, target, length):
        origin = levels[start].copy()
        end = start+round(FS*length)
        levels[start:end] = np.linspace(origin, target, end-start, endpoint=False)
        levels[end:] = target

    for tick, cue in cues.items():
        start = round(tick*FS/60)
        ripple = tick == 240
        mood = 'ripple' if ripple else 'calm'
        ramp(start, gains(.5, mood, reduction if ripple else focus), .046)
        ramp(start+len(cue), gains(.5, mood), .34)
        if ripple:
            ramp(start+FS, gains(.5), .34)
    ramp(round(385/60*FS), gains(1), .8)
    at = round(finale/60*FS)
    ramp(at, gains(1, 'finale'), .18)
    width = round(1.2*FS)
    ramp(at+width, gains(1), .34)
    bed = sum(levels[:, i:i+1]*x[:n] for i, x in enumerate(stems))
    bed[at:at+width] += sting[-width:]*.52
    ratios = []
    for tick, cue in cues.items():
        start = round(tick*FS/60)
        ratios.append(db(cue)-db(bed[start:start+len(cue)]))
    assert np.allclose(levels[2*FS+FS//2], gains(.5))
    assert np.allclose(levels[-1], gains(1)) and np.isfinite(bed).all()
    assert np.max(np.abs(bed)) < 1
    return [*meter(bed), *ratios]


def drop_margins(stems, offset, landings, frown, focus):
    """Isolate the same short frown at each replay landing, including after loop wraps."""
    envelope = np.clip(np.arange(len(frown))/(.046*FS), 0, 1)
    envelope = (1+(10**(focus/20)-1)*envelope)[:, None]
    margins = []
    for tick in landings:
        lap, playhead = divmod(offset + round(tick*FS/60), FS*96)
        idx = (np.arange(len(frown))+playhead) % (FS*96)
        segment = sum(w*x[idx] for w,x in zip(gains(.5, variation=lap), stems))
        margins.append(db(frown) - db(segment*envelope))
    return margins


def main():
    approval = json.loads((HERE.parent/'approval.json').read_bytes())['reviewed_sha256']
    for name, value in approval.items():
        if name.endswith('.m4a') and digest(V2/Path(name).name) != value:
            raise ValueError('Staged track mismatch ' + name)
    assert len(approval) == 23
    print('OFFLINE EBU R128, stereo 32000 Hz')
    print(subprocess.check_output(['ffmpeg','-version'], text=True).splitlines()[0])
    subprocess.run([sys.executable, '-B', ROOT/'ci/clarity_audio.py'], check=True)
    trials = {key: parameters(key) for key in 'ABC'}
    print('fade seconds, duck dB, rider and frown duck dB', trials)
    assert trials == {'A': (.38,-6,-6), 'B': (.60,-6,-6), 'C': (.38,-6,-9)}
    bars = verify_phrases()
    opening = pcm(V2/'opening.m4a', 30)
    joy = pcm(V2/'joy.m4a', 96)
    cues = {60: pcm(samples('cat')[4])*.82, 180: pcm(SOUND/'Six/hmm.wav')*.12,
            240: pcm(SOUND/'Six/chain3.wav')*.8}
    print('preset route crossingMin_dBFS crossingJump_dB stageMin_dBFS stageJump_dB '
          'wrapStep tail_dBFS stem_LUFS stem_dBTP dynamic_LUFS dynamic_dBTP cat_dB frown_dB chain3_dB')
    grouped = {key: [] for key in trials}
    margins = {key: [] for key in trials}
    for i, route in enumerate('bus cafe theater wedding ferry concert rush'.split()):
        v = 'bus' if route == 'rush' else route
        if route != 'rush':
            stop = 8*i+1
            trace = json.loads((ROOT/f'replays/golden/stages/{stop:02}.json').read_bytes())
            assert trace['venueId'] == v and trace['seed'] == 227
            landings = [e['tick'] + trace['tuning']['animTicks'] for e in trace['inputs']
                        if 'drop' in e['event']]
        else:
            landings = [385]  # First wave, release 360, next tick consumes input, +24 to land.
        stems = [pcm(V2/f'{kind}-{v}.m4a', 96) for kind in ('base', 'color')] + [joy]
        sting = pcm(V2/f'sting-{v}.m4a', 4)
        offset = bars[v]*2*FS
        static = sum(w*x for w,x in zip(gains(.5), stems))
        step = max(abs(static[0]-static[-1]))
        tail = max(db(ch) for ch in static[-round(.003*FS):].T)
        loud, peak = meter(static)
        assert -24 <= loud <= -22 and peak <= -6 and tail <= -45
        # Reproduce the same crossing interval and 60 Hz commands as the live profile.
        stage = sum(w*x[offset:offset+FS] for w,x in zip(gains(0), stems))
        snippets = [x[offset:offset+9*FS] for x in stems]
        finale = 385 if route == 'rush' else 420
        for preset, (fade, reduction, focus) in trials.items():
            first = cross(opening[4*FS:], sting, fade)
            second = cross(sting[round(1.44*FS):], stage, fade)
            dynamic = trajectory(snippets, sting, cues, reduction, focus, finale)
            row = [*first, *second, step, tail, loud, peak, *dynamic]
            margins[preset].extend(drop_margins(stems, offset, landings, cues[180], focus))
            grouped[preset].append(row)
            print(preset, route, ' '.join(f'{x:.7f}' if j == 4 else f'{x:.3f}' for j,x in enumerate(row)))
    for preset, rows in grouped.items():
        m = np.array(rows)
        windows = margins[preset]
        assert len(windows) == 58
        print(f'{preset} {len(windows)} isolated landing frowns, '
              f'median margin {np.median(windows):.3f} dB, minimum {min(windows):.3f} dB')
        print(f'{preset} worst handoff floor {m[:,[0,2]].min():.3f} dBFS, '
              f'maximum 50 ms change {m[:,[1,3]].max():.3f} dB, '
              f'mean call margin {m[:,10].mean():.3f} dB, mean frown margin {m[:,11].mean():.3f} dB')
    print('SKIPPED native timing, drops, restoration and frame budget in this PCM probe. See live.sh.')

if __name__ == '__main__':
    main()
