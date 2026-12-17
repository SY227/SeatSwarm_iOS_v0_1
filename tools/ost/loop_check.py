"""Decoded integration meters for music slots, independent of the app bundle.

The AAC packet bound applies to both clocks. Seam measurements stop at the
presentation boundary so packet padding cannot hide a discontinuity. Compare
every channel to its own adjacent-sample distribution. A silent edge does not
establish a silent final bar, steady tempo, or perceptual loop quality.
"""
import json
import math
import os
from pathlib import Path
import re
import subprocess

import numpy as np


def _run(*args):
    result = subprocess.run(args, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            env=dict(os.environ, LC_ALL='C'))
    if result.returncode:
        raise ValueError(result.stderr.decode(errors='replace')[-600:])
    return result


def _meter(*inputs):
    result = _run('ffmpeg', '-nostdin', '-v', 'info', '-hide_banner', '-nostats',
                  '-xerror', '-threads', '1', '-filter_threads', '1',
                  '-filter_complex_threads', '1', *inputs)
    summary = result.stderr.decode(errors='replace').split('Summary:')[-1]
    level = re.search(r'I:\s+([-\d.]+) LUFS', summary)
    peak = re.search(r'Peak:\s+([-\d.]+) dB(?:FS|TP)', summary)
    if not level or not peak:
        raise ValueError(f'Invalid EBU R128 summary: {summary[-400:]}')
    return result.stdout, float(level[1]), float(peak[1])


def _dbfs(x):
    # Return the louder channel's RMS, with the same floor as INV-108.
    return round(10*math.log10(max(float(np.mean(x*x, axis=0, dtype=np.float64).max()),
                                   1e-12)), 3)


def _boundary(signal):
    """Report the pair for the channel nearest to (or over) its limit."""
    ratios = []
    for i, channel in enumerate(signal.T):
        steps = np.diff(channel)
        np.abs(steps, out=steps)
        limit = float(np.quantile(steps, 0.999, overwrite_input=True))
        wrap = abs(float(channel[0]) - float(channel[-1]))
        ratios.append((wrap/max(limit, 1e-30), i, wrap, limit))
    _, index, step, p999 = max(ratios)
    return index+1, step, p999


def analyze(path: Path) -> dict:
    path = Path(path)
    stream = json.loads(_run('ffprobe', '-v', 'error', '-select_streams', 'a:0',
                             '-show_entries', 'stream=codec_name,sample_rate,channels,'
                             'duration,bit_rate:format=format_name', '-of', 'json',
                             str(path)).stdout)
    info = stream['streams'][0]
    rate = int(info['sample_rate'])
    channels = int(info['channels'])
    duration = float(info['duration'])
    data, level, peak = _meter('-i', str(path), '-map', '0:a:0', '-af',
                               'ebur128=peak=true:framelog=verbose', '-f', 'f32le', '-')
    native = np.frombuffer(data, dtype='<f4').reshape(-1, channels)
    signal = native[:round(rate*duration)]
    if len(signal) < 2 or not np.isfinite(native).all():
        raise ValueError(f'Invalid audio samples in {path}')
    title = path.stem in ('opening', 'lanternNight', 'quietRideHome')
    tail = 1.2 if path.stem.startswith('sting-') else 180/(96 if title else 90)
    edge = round(rate*0.003)
    index, step, p999 = _boundary(signal)
    return dict(duration_s=duration, decoded_s=len(native)/rate,
                codec=info['codec_name'], sample_rate=rate, channels=channels,
                bitrate=int(info.get('bit_rate', 0)),
                m4a=path.suffix == '.m4a' and 'm4a' in stream['format']['format_name'].split(','),
                lufs=level, true_peak_dbtp=peak,
                clipped_samples=int(np.count_nonzero(np.abs(native) >= 1.0)),
                head_dbfs=_dbfs(signal[:edge]), edge_dbfs=_dbfs(signal[-edge:]),
                tail_dbfs=_dbfs(signal[-round(rate*tail):]), tail_s=tail,
                step=step, p999=p999, seam_channel=index)


def gates(stats: dict, target_s: float, reference_lufs: float) -> dict:
    """The caller separately checks entry grid, phase group and human signoff."""
    level = stats['lufs']
    clocks = [round(stats[k]*32000) for k in ('duration_s', 'decoded_s')]
    expected = round(target_s*32000)
    # Durations map to 48 bars at 90, 16/32/24 bars at 96 or two bars at 90.
    valid = target_s in (96, 30, 60, 45, 4)
    length = valid and all(abs(n-expected) <= 1024 for n in clocks)
    if target_s == 4:
        length = all(n == expected for n in clocks)
    return {'INV-123': stats['codec'] == 'aac' and stats['m4a'] and
            stats['sample_rate'] == 32000 and stats['channels'] == 2 and
            abs(stats['bitrate']-64000) <= 6400,
            'INV-124': abs(level+23) <= 1 and abs(level-reference_lufs) <= 1 and
            stats['true_peak_dbtp'] <= -6 and stats['clipped_samples'] == 0,
            'INV-126': length and 0 <= clocks[1]-clocks[0] <= 1024,
            'INV-128': target_s == 4 or (stats['step'] <= stats['p999']
                                        and stats['edge_dbfs'] <= -45)}


def quote(lead_path: Path, sting_path: Path, offset_s: int) -> float:
    """Use the exact 3.6-second excerpt and normalized product in drive_check."""
    def excerpt(path, start):
        data = _run('ffmpeg', '-nostdin', '-v', 'error', '-threads', '1',
                    '-filter_threads', '1', '-ss', str(start), '-i', str(path),
                    '-t', '3.6', '-ac', '1', '-ar', '8000', '-f', 's16le', '-').stdout
        if len(data) != 57600:
            raise ValueError(f'Short quote in {path}')
        return np.frombuffer(data, dtype='<i2').astype(np.int64)

    x = excerpt(lead_path, offset_s)
    y = excerpt(sting_path, 0)
    norm = math.sqrt(int(x @ x)*int(y @ y))
    return int(x @ y)/norm if norm else 0.0


def opening_mix(opening_path: Path, bus_sting_path: Path) -> dict:
    """Check 04 over 01 using the firstBus levels from drive_check.jobs."""
    _, level, peak = _meter('-i', str(opening_path), '-i', str(bus_sting_path),
                            '-filter_complex', "amix=inputs=2:normalize=0:"
                            "weights='0.98366661 0.18',ebur128=peak=true:framelog=verbose",
                            '-f', 'null', '-')
    return {'lufs': level, 'true_peak_dbtp': peak,
            'pass': abs(level+23) <= 1 and peak <= -6}
