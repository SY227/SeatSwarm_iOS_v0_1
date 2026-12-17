"""OST v2 decoded measurements. Source files stay immutable.

Use --baseline for the installed set. Add --frown docs/ost/audition/hmm.wav
to evaluate an alternate set without installing it. --check checks the selected
CSV instead of writing it. Only --pin can update the expected hash list.
"""
import argparse
import array
import ast
from concurrent.futures import ThreadPoolExecutor
import csv
from hashlib import sha256
import io
import json
import math
import os
from pathlib import Path
import re
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
SOUND = ROOT / 'app/Assets/Sound'
DOCS = ROOT / 'docs/ost'
BEFORE = ROOT / 'docs/evidence/ost-v2/acceptance-before.csv'
REFERENCE = DOCS / 'manifest.json'
CANDIDATE = DOCS / 'audition/hmm.wav'
FROWN = 'Six/hmm.wav'
VENUES = 'bus cafe theater wedding ferry concert'.split()
ROLES = {'base':'Bed','color':'Lead','sting':'Sting'}
NUMBERS = {'opening':('01','Title',16,96), 'joy':('20','Joy',48,90),
           'lanternNight':('21','Ending',32,96), 'quietRideHome':('22','Ending',24,96)}
for vi, venue in enumerate(VENUES):
    for ki, key in enumerate(ROLES):
        NUMBERS[f'{key}-{venue}'] = (f'{vi*3+ki+2:02}', ROLES[key], 2 if key=='sting' else 48, 90)
CUES = {f'Drive/{n}.m4a':v for n,v in NUMBERS.items()}
FIELDS = ('file cue role duration_s codec sample_rate channels bitrate lufs true_peak_dbtp '
          'rms_dbfs loop_tail quote_corr sha256 result reasons overall_rms_dbfs '
          'start_pitch tail_dbfs edge_dbfs start_snr_db encoded_duration_s').split()
RATE = 8000


def installed():
    return {p.relative_to(SOUND).as_posix():p for p in sorted(SOUND.rglob('*'))
            if p.is_file() and p != SOUND/'Drive/manifest.json'}


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def pin():
    data = {'installed':{n:digest(p) for n,p in installed().items()}}
    if CANDIDATE.is_file():
        data['audition'] = {FROWN:digest(CANDIDATE)}
    REFERENCE.write_text(json.dumps(data, indent=2, sort_keys=True)+'\n')


def checked(command, payload=None):
    result = subprocess.run(command, input=payload, stderr=subprocess.PIPE, stdout=subprocess.PIPE,
                            env=dict(os.environ, LC_ALL='C'))
    if result.returncode:
        raise ValueError(result.stderr.decode(errors='replace')[-1000:])
    return result


def stream(path):
    # A .calls bank is 16 length-prefixed ADTS clips. Meter their sequential
    # playback as one programme, excluding all non-audio length bytes.
    if path.suffix != '.calls':
        return ['-i',str(path)],None
    blob = path.read_bytes()
    clips, pos = [], 0
    while pos < len(blob):
        length = struct.unpack_from('<I',blob,pos)[0]
        pos += 4
        clip = blob[pos:pos+length]
        if len(clip)!=length or not clip.startswith(b'\xff'):
            raise ValueError(f'Invalid ADTS bank {path}')
        clips.append(clip)
        pos += length
    if len(clips)!=16 or len(set(clips))!=16:
        raise ValueError(f'Expected 16 distinct calls in {path}')
    return ['-f','aac','-i','-'], b''.join(clips)


def kind(name):
    if name in CUES:
        return CUES[name][1]
    if name.endswith('.calls'):
        return 'Calls'
    if name.startswith('air-'):
        return 'Ambience'
    if name.startswith('Drive/cue-'):
        return 'World'
    if name == FROWN:
        return 'Frown'
    if name.startswith('Six/chain'):
        return 'Chain'
    if name in ('journey.wav','sunshine.wav'):
        return 'Legacy'
    if name in ('parentDuck.wav','duckling.wav','parrot.wav','owl.wav','cat.wav',
                'dog.wav','bunny.wav','skunk.wav'):
        return 'Fallback'
    return 'Foley'


def parse_log(pattern, log):
    hits = re.findall(pattern,log)
    if not hits:
        raise ValueError('Missing FFmpeg metric '+pattern+'\n'+log[-650:])
    return hits


def capture(item):
    name,path = item
    args,payload = stream(path)
    probe = ['ffprobe','-v','error','-select_streams','a:0','-show_entries',
             'stream=codec_name,sample_rate,channels,duration,bit_rate','-of','json',*args]
    info = json.loads(checked(probe,payload).stdout)['streams'][0]
    rate = int(info['sample_rate'])
    stats = ('astats=measure_perchannel=RMS_level:'
             'measure_overall=RMS_level+Number_of_samples,ebur128=peak=true:framelog=verbose')
    loop = name in CUES and kind(name)!='Sting'
    out = ['-ac','1','-ar',str(RATE),'-f','f32le','-'] if loop else ['-f','null','-']
    result = checked(['ffmpeg','-xerror','-nostats','-hide_banner','-v','info','-threads','1',
                      '-filter_threads','1',*args,'-af',stats,*out],payload)
    log = result.stderr.decode(errors='replace')
    summary = log.split('Summary:')[-1]
    lufs = float(parse_log(r'I:\s+([-\d.]+) LUFS',summary)[-1])
    peak = float(parse_log(r'Peak:\s+([-\d.]+) dB(?:FS|TP)',summary)[-1])
    samples = float(parse_log(r'Number of samples:\s*(\d+)',log)[-1])
    rms = parse_log(r'RMS level dB:\s*([-\d.]+)',log)
    if samples<=0 or len(rms)!=int(info['channels'])+1:
        raise ValueError('Missing decoded channel measurements in '+name)
    duration = samples/rate
    bps = round(len(payload)*8/duration) if payload else int(info['bit_rate'])
    row = dict.fromkeys(FIELDS,'')
    row.update(file=name,cue=CUES[name][0] if name in CUES else '',role=kind(name),
               duration_s=f'{duration:.6f}',codec=info['codec_name'],sample_rate=str(rate),
               channels=str(info['channels']),bitrate=str(bps),
               # EBU R128 integrated readings need at least one 400 ms block.
               lufs=f'{lufs:.1f}' if duration>=.4 and lufs>-70 else 'N/A',
               true_peak_dbtp=f'{peak:.1f}', rms_dbfs=f'{float(rms[0]):.3f}',
               overall_rms_dbfs=f'{float(rms[-1]):.3f}', sha256=digest(path),
               encoded_duration_s=info.get('duration',''), loop_tail='once')
    if loop:
        loop_metrics(row,result.stdout)
    elif row['role']=='Ambience':
        row['loop_tail']='ambient'
    elif row['role'] in ('Fallback','Legacy'):
        row['loop_tail']='source'
    elif row['role']=='Calls':
        row['loop_tail']='16 clips'
    return row


def db(value):
    return 20*math.log10(max(1e-6,value))


def rms(block):
    return math.sqrt(sum(x*x for x in block)/len(block))


def loop_metrics(row,raw):
    # The 96-second stems have active harmony up to their 9 ms release.
    # A cleared edge and an entirely silent last bar are different tests.
    signal = array.array('f')
    signal.frombytes(raw)
    if sys.byteorder!='little':
        signal.byteswap()
    _,role,bars,bpm = CUES[row['file']]
    bar = round(180*RATE/bpm)
    signal = signal[:bars*bar]  # Exclude padded final AAC frames.
    start = signal[:round(.35*RATE)]
    name,midi = {'Bed':('D2',38), 'Joy':('F#3',54), 'Title':('A5',81)}.get(role,('A4',69))
    frequency = 440*2**((midi-69)/12)
    # Compare a Hann-windowed projection at the target pitch to its two
    # adjacent semitones. This tests presence, not a monophonic transcription.
    win = [v*(1-math.cos(2*math.pi*j/(len(start)-1))) for j,v in enumerate(start)]
    def component(step):
        omega = 2*math.pi*frequency*2**(step/12)/RATE
        coeff = 2*math.cos(omega)
        q1 = q2 = 0.
        for x in win:
            q1,q2 = x+coeff*q1-q2,q1
        return math.sqrt(max(0,q1*q1+q2*q2-coeff*q1*q2))
    ratio = component(0)/max(1e-12,component(-1),component(1))
    tail = db(rms(signal[-bar:]))
    edge = db(rms(signal[-round(.003*RATE):]))
    row.update(loop_tail='clear' if edge<=-45 else 'active',start_pitch=name,
               tail_dbfs=f'{tail:.1f}', edge_dbfs=f'{edge:.1f}', start_snr_db=f'{db(ratio):.1f}')


def sense(files):
    with ThreadPoolExecutor(max_workers=4) as pool:
        rows = list(pool.map(capture,files.items()))
    return {r['file']:r for r in rows}


def quote_scores():
    # Repeat drive_check.py's exact decode, seek and correlation convention.
    source = ast.parse((ROOT/'tools/audio/drive.py').read_text())
    bars = next(ast.literal_eval(n.value) for n in source.body
                if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name)
                and n.targets[0].id == 'MOTIF_BAR')
    if set(bars)!=set(VENUES):
        raise ValueError('Missing or extra entry bar')

    def excerpt(asset, seconds):
        path = SOUND/'Drive'/(asset+'.m4a')
        raw = checked(['ffmpeg','-v','error','-ss',str(seconds),'-i',str(path),'-t','3.6',
                       '-ac','1','-ar','8000','-f','s16le','-']).stdout
        if len(raw)!=57600:
            raise ValueError('Short quote window in '+asset)
        samples = array.array('h')
        samples.frombytes(raw)
        if sys.byteorder!='little':
            samples.byteswap()
        return samples

    def dot(a,b):
        return sum(x*y for x,y in zip(a,b))

    def correlate(venue):
        a = excerpt('color-'+venue, 2*bars[venue])
        b = excerpt('sting-'+venue, 0)
        value = dot(a,b)/math.sqrt(max(1,dot(a,a)*dot(b,b)))
        return 'Drive/sting-'+venue+'.m4a',value

    with ThreadPoolExecutor(max_workers=3) as pool:
        return dict(pool.map(correlate,VENUES))


def assess(rows, expected):
    quotes = quote_scores()
    drive = json.loads((SOUND/'Drive/manifest.json').read_text())
    if set(rows)!=set(expected) or not set(CUES).issubset(rows):
        raise ValueError('Manifest set mismatch: '+str(sorted((set(rows)^set(expected))|(set(CUES)-set(rows)))))
    if set(drive)!={Path(p).name for p in rows if p.startswith('Drive/')}:
        raise ValueError('Drive manifest set mismatch')
    for name,row in rows.items():
        errors = []
        def require(ok, error):
            if not ok:
                errors.append(error)
        require(row['sha256']==expected[name], 'OST SHA-256 mismatch')
        if name.startswith('Drive/'):
            require(drive[Path(name).name]==row['sha256'], 'Drive SHA-256 mismatch')
        require(float(row['true_peak_dbtp'])<=-6, 'peak > -6 dBTP')
        lufs = -math.inf if row['lufs']=='N/A' else float(row['lufs'])
        duration = float(row['duration_s'])
        def length(target):
            require(abs(duration-target)<=.05, 'decoded duration')
            require(abs(float(row['encoded_duration_s'])-target)<=.05, 'presentation duration')
        if name in CUES:
            cue,role,bars,bpm = CUES[name]
            length(bars*3*60/bpm)
            require(row['codec']=='aac' and row['channels']=='2' and row['sample_rate']=='32000',
                    'music format')
            # Proposed tolerance for AAC variable bitrate around the 64 kb/s target.
            require(abs(int(row['bitrate'])-64000)<=6400, 'music bitrate')
            require(-24<=lufs<=-22, 'music LUFS')
            if name in quotes:
                row['quote_corr']=f'{quotes[name]:.6f}'
                require(quotes[name]>.6, 'quote correlation')
            else:
                require(row['loop_tail']=='clear','loop edge')
                require(float(row['start_snr_db'])>=6,'restart pitch')
        elif row['role']=='Ambience':
            length(20)
            require(-36<=lufs<=-32, 'ambience LUFS')
        elif row['role']=='World':
            length(2)
        elif name==FROWN:
            require(float(row['rms_dbfs'])<=float(rows['Six/chain3.wav']['rms_dbfs']),
                    'INV-110 frown RMS exceeds chain3')
        row['reasons']=' / '.join(errors)
        row['result']='FAIL' if errors else 'PASS'


def serialize(rows):
    out = io.StringIO(newline='')
    writer = csv.DictWriter(out, fieldnames=FIELDS,lineterminator='\n')
    writer.writeheader()
    for row in sorted(rows.values(),key=lambda r:(r['cue'] or 'ZZ',r['file'])):
        writer.writerow(row)
    return out.getvalue()


def fresh(rows, target):
    # FFmpeg builds may differ in the last digits of their meters. A changed
    # asset digest, role, decision, name or criterion always invalidates the sheet.
    with target.open(newline='') as fh:
        reader = csv.DictReader(fh)
        if reader.fieldnames!=FIELDS:
            raise ValueError(f'Stale schema in {target}')
        entries=list(reader)
    old = {r['file']:r for r in entries}
    if old.keys()!=rows.keys() or len(old)!=len(entries) or any(None in r or None in r.values() for r in entries):
        raise ValueError(f'Stale file list in {target}')
    rounding = {'rms_dbfs':.02,'overall_rms_dbfs':.02,'true_peak_dbtp':.11,'lufs':.11,
                'tail_dbfs':.11,'edge_dbfs':.31,'start_snr_db':.16,'quote_corr':.0001}
    for name,row in rows.items():
        for key,value in row.items():
            saved=old[name][key]
            if saved==value:
                continue
            if key in rounding and abs(float(value)-float(saved))<=rounding[key]:
                continue
            # AAC versions may retain a partially padded last packet. Only accept
            # the exact presentation time or the last complete 1,024-sample frame
            # with a matching container duration, byte digest and PASS decision.
            if key=='duration_s' and row['codec']=='aac' and row['encoded_duration_s']:
                rate = int(row['sample_rate'])
                end = round(float(row['encoded_duration_s'])*rate)
                legal = {end, math.ceil(end/1024)*1024}
                if all(abs(float(t)*rate-round(float(t)*rate))<.05 and round(float(t)*rate) in legal
                       for t in [saved,value]):
                    continue
            raise ValueError(f'Stale measurement {name} {key}: {saved} vs {value}')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    modes=parser.add_mutually_exclusive_group()
    modes.add_argument('--baseline',action='store_true',help='Strict installed set, no overlay')
    modes.add_argument('--frown',type=Path,help='Alternate PCM asset in place of Six/hmm.wav')
    modes.add_argument('--pin',action='store_true',help='Explicit maintenance only. Refresh expected hashes')
    parser.add_argument('--output',type=Path)
    parser.add_argument('--check',action='store_true',help='Compare existing sheet without rewriting')
    args=parser.parse_args()
    if args.pin:
        if args.check or args.output:
            parser.error('--pin is a standalone command')
        pin()
        return
    files = installed()
    data = json.loads(REFERENCE.read_text())
    expected = data['installed'].copy()
    out = args.output or (DOCS/'acceptance.csv' if args.frown else BEFORE)
    if args.frown:
        if not data.get('audition',{}).get(FROWN):
            raise ValueError('Missing audition hash')
        if digest(files[FROWN]) != expected[FROWN]:
            raise ValueError('Changed installed frown, review the original before checking an overlay')
        files[FROWN]=args.frown
        expected[FROWN]=data['audition'][FROWN]
        print('Panel: audition overlay only. The app still loads its installed frown.')
    else:
        print('Panel: installed app audio without overlays.')
    rows = sense(files)
    assess(rows,expected)
    if args.check:
        fresh(rows,out)
        print('Sheet matches decoded assets.')
    else:
        out.parent.mkdir(parents=True,exist_ok=True)
        out.write_text(serialize(rows),encoding='utf-8')
    loops = [rows[k] for k in CUES if rows[k]['role']!='Sting']
    scores = [float(row['quote_corr']) for row in rows.values() if row['quote_corr']]
    good = sum(row['result']=='PASS' for row in rows.values())
    print(f'INV-101,107: {sum(rows[k]["result"]=="PASS" for k in CUES)}/{len(CUES)} music, '
          f'{len(rows)} files, {sum(r["role"]=="Calls" for r in rows.values())} call banks.')
    print(f'INV-108: {len(loops)} loop probes. Highest final 3 ms RMS '
          f'{max(float(r["edge_dbfs"]) for r in loops):.1f} dBFS. Minimum onset contrast '
          f'{min(float(r["start_snr_db"]) for r in loops):.1f} dB.')
    print(f'INV-109: {len(scores)} quotes {min(scores):.3f} to {max(scores):.3f}.')
    print(f'INV-110: frown {rows[FROWN]["rms_dbfs"]} dBFS, '
          f'chain3 {rows["Six/chain3.wav"]["rms_dbfs"]} dBFS.')
    print(f'INV-115: {good}/{len(rows)} rows PASS.')
    for name,row in rows.items():
        if row['result']=='FAIL':
            print(f'FAIL {name}: {row["reasons"]}')
    if good!=len(rows):
        raise SystemExit(1)


if __name__=='__main__':
    try:
        main()
    except (ValueError, OSError, KeyError, struct.error) as exc:
        sys.exit(f'OST measurement failed: {exc}')
