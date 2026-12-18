"""Check installed Drive assets. Add --loudness for an FFmpeg EBU R128 pass."""
import argparse
import ast
import array
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[2]
SOUND = ROOT / 'app/Assets/Sound'
DRIVE = SOUND / 'Drive'
VENUES = 'bus cafe theater wedding ferry concert'.split()
MUSIC = {'joy':96, 'opening':30, 'quietRideHome':45, 'lanternNight':60}
for venue in VENUES:
    MUSIC.update({'base-'+venue:96, 'color-'+venue:96, 'sting-'+venue:4})
PASSENGERS = 'cat owl parrot skunk bunny duckling parentDuck dog'.split()
CUES = 'landmark tunnel glare band construction horn bakery fishmarket flowers'.split()


def samples(name):
    payload = (DRIVE/(name+'.calls')).read_bytes()
    index = 0
    result = []
    for _ in range(4*4):
        length, = struct.unpack_from('<I',payload,index)
        index += 4
        clip = payload[index:index+length]
        assert len(clip)==length and clip[:1]==b'\xff' and clip[1] & 0xf0 == 0xf0, name
        result.append(clip)
        index += length
    assert index==len(payload) and len(set(result))==16, name
    return result


def verify_phrases():
    source = ast.parse((ROOT/'tools/audio/drive.py').read_text())
    values = {node.targets[0].id: ast.literal_eval(node.value) for node in source.body
              if isinstance(node, ast.Assign) and isinstance(node.targets[0], ast.Name)
              and node.targets[0].id in ('MOTIF_BAR', 'TUNE')}
    assert 'MOTIF_BAR' in values, 'Missing four-bar venue phrases'
    bars = values['MOTIF_BAR']
    tune = values['TUNE']
    assert set(bars) == set(VENUES)
    assert all(0 <= n <= len(tune)-4 and n % 4 == 0 for n in bars.values())
    assert len({str(tune[n:n+4]) for n in bars.values()}) == len(VENUES)
    synth = ast.parse((ROOT/'tools/audio/venues.py').read_text())
    assert any(isinstance(f, ast.FunctionDef) and f.name=='note' for f in synth.body)
    player = (ROOT/'app/Audio/BusAudio.swift').read_text()
    for venue, bar in bars.items():
        assert f'case .{venue}: return {bar}' in player, venue
    return bars


def verify_quotes(bars):
    # Cross-correlate the ACTUAL decoded lead with each crossing, including
    # its accompaniment. Two bars of each opening phrase last four seconds.
    def excerpt(name, offset):
        raw = subprocess.check_output(['ffmpeg','-v','error','-ss',str(offset),'-i',
            str(DRIVE/(name+'.m4a')), '-t','3.6','-ac','1','-ar','8000','-f','s16le','-'])
        return array.array('h', raw)

    def dot(a, b):
        return sum(x*y for x, y in zip(a, b))

    for venue, bar in bars.items():
        x, y = excerpt('color-'+venue, 2*bar), excerpt('sting-'+venue, 0)
        corr = dot(x, y)/(dot(x,x)*dot(y,y))**.5
        print(f'Quote {venue:8} bars {bar+1:2}–{bar+4:2}, lead correlation {corr:.3f}')
        assert corr > .6, venue


def verify():
    manifest = json.loads((DRIVE/'manifest.json').read_text())
    names = {name+'.m4a' for name in MUSIC}
    names |= {'cue-'+name+'.m4a' for name in CUES}
    names |= {name+'.calls' for name in PASSENGERS}
    assert set(manifest)==names
    for entry in sorted(names):
        data = (DRIVE/entry).read_bytes()
        assert hashlib.sha256(data).hexdigest()==manifest[entry], entry
    for path in (ROOT/'content/stages').glob('*/*.json'):
        stage = json.loads(path.read_text())
        for item in stage['timeline']+stage['events']:
            if item.get('cue') is not None:
                assert item['cue'] in CUES, path
    bank = [clip for name in PASSENGERS for clip in samples(name)]
    assert len(set(bank))==128
    print(f'Drive score: {len(MUSIC)} music tracks, {len(CUES)} world sounds, {len(bank)} unique calls.')


def meter(item):
    name, args, data, seconds, target = item
    cmd = ['ffmpeg','-v','info','-hide_banner','-nostats','-threads','1','-filter_threads','1',
           '-filter_complex_threads','1',*args,'-ar','32000','-ac','1','-f','s16le','-']
    # FFmpeg 6 reports the last block's start. Count frames at a fixed output
    # rate after ebur128, preserving the original stereo meter and true peak.
    run = subprocess.run(cmd, input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)
    log = run.stderr.decode()
    summary = log.split('Summary:')[-1]
    value = float(re.search(r'I:\s+([-\d.]+)',summary)[1])
    peak = float(re.search(r'Peak:\s+([-\d.]+)',summary)[1])
    if not run.stdout or len(run.stdout) % 2:
        raise ValueError('Missing or incomplete PCM frames for ' + name)
    observed = len(run.stdout) / (2 * 32000)
    ok = peak<=-6 and (seconds is None or abs(observed-seconds)<.045)
    if target is not None:
        ok &= target[0]<=value<=target[1]
    print(f'{name:26} {observed:6.2f}s {value:6.1f} LUFS {peak:6.1f} dBTP {"PASS" if ok else "FAIL"}',
          flush=True)
    return ok


def jobs():
    band = (-24,-22)
    test = ['-af', 'ebur128=peak=true']
    for name,duration in MUSIC.items():
        yield name,['-i',str(DRIVE/(name+'.m4a')),*test],None,duration,band
    intro = ['-i',str(DRIVE/'opening.m4a'),'-i',str(DRIVE/'sting-bus.m4a')]
    pair = "amix=inputs=2:normalize=0:weights='0.98366661 0.18',ebur128=peak=true"
    yield 'firstBus', [*intro,'-filter_complex',pair],None,30,band
    for name in CUES:
        yield name,['-i',str(DRIVE/('cue-'+name+'.m4a')),*test],None,2,None
    for name in 'door breeze lift land happy ruleTick ruleChord stamp'.split():
        yield name,['-i',str(SOUND/(name+'.wav')),*test],None,None,None
    for name in PASSENGERS:
        for i,clip in enumerate(samples(name)):
            yield name+str(i),['-f','aac','-i','-',*test],clip,None,None
    for venue in VENUES:
        # Mono ambience is measured before stereo playback, with its shipped gain.
        path = str(SOUND/('air-'+venue+'.m4a'))
        yield 'air-'+venue,['-i',path,'-af','volume=1.0,ebur128=peak=true'],None,20,(-36,-32)
        source = []
        for t in ('base-'+venue,'color-'+venue,'joy'):
            source.extend(['-i',str(DRIVE/(t+'.m4a'))])
        for color in (.42,.61,.28):
            for joy in (0,.48):
                base = (1-color**2-joy**2)**.5
                expr = f"amix=inputs=3:normalize=0:weights='{base} {color} {joy}',ebur128=peak=true"
                yield f'{venue} c{color} j{joy}',[*source,'-filter_complex',expr],None,96,band


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--loudness',action='store_true')
    opts=parser.parse_args()
    bars = verify_phrases()
    verify()
    if opts.loudness:
        verify_quotes(bars)
        with ThreadPoolExecutor(3) as pool:
            results = list(pool.map(meter,jobs()))
        print('Loudness passed',sum(results),'of',len(results))
        if not all(results):
            raise SystemExit(1)
