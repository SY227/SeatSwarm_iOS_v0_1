"""Verify supplied archives and replay their exact ZIP bytes from the unpacked sources.

The lossless envelope records original file headers and central directory bytes.
Raw DEFLATE level six reconstructs all 36 original members. No second copy of the
42 MB archives is required. The external archive path is also supported.
"""
import base64, csv, hashlib, io, json, os, shutil, struct, tempfile, zipfile, zlib
from pathlib import Path, PurePosixPath

ROOT=Path(__file__).resolve().parents[2]
ASSETS=ROOT/'assets/ost-v2'
SOURCE=ASSETS/'input'
DOC=ROOT/'docs/ost/integration'
LOG=ROOT/'docs/evidence/ost-v2-integration'
DRIVE=ROOT/'app/Assets/Sound/Drive'
V1=ASSETS/'v1'
V2=ASSETS/'v2'
DB=ROOT/'docs/evidence/ost-v2/music-before.json'
ENVELOPE=DOC/'input-lock.json'
PINS={
 'SeatSwarm_OST_v2_1_game-ready.zip':'b19a3fe1596f398c345d9f16ba75f4efdd5b1bab621a1aa0e966478d1a78020c',
 'SeatSwarm_OST_v2_2_originals_part1.zip':'8f5b2ce3fcce59cfdfcfba74380795cf63cc0578c234eb0d6c767b43c4d89459',
 'SeatSwarm_OST_v2_3_originals_part2.zip':'b7bd34471f1dfa7de8b3ee8b2526f06ae94fae83fc4eded448bf027e5d3c209e'}
def need(test,msg):
    if not test: raise ValueError(msg)
def digest(blob):return hashlib.sha256(blob).hexdigest()
def sha(path):return digest(path.read_bytes())
def pack(b):return base64.b64encode(b).decode()
def unpack(s):return base64.b64decode(s,validate=True)
def checked(z):
    files=z.infolist()
    need(len(set(z.namelist()))==len(files) and z.testzip() is None,'Corrupt archive')
    for f in files:
        p=PurePosixPath(f.filename)
        need(not p.is_absolute() and '..' not in p.parts and '\\' not in f.filename and not f.is_dir(),'Unsafe archive member')
    return files

def lock(name,b):
    need(digest(b)==PINS[name],'Archive hash '+name)
    with zipfile.ZipFile(io.BytesIO(b)) as z:
        rows=[]; pos=0
        for f in checked(z):
            data=z.read(f)
            start=f.header_offset+30+sum(struct.unpack_from('<HH',b,f.header_offset+26))
            rows.append(dict(path=f.filename,sha256=digest(data),header=pack(b[pos:start])))
            pos=start+f.compress_size
            need(f.compress_type==8 and zlib.compress(data,6)[2:-4]==b[start:pos],'Cannot reproduce '+f.filename)
        return dict(sha256=digest(b),members=rows,directory=pack(b[pos:]))

def verify(import_dir=None):
    if import_dir:
        locks={n:lock(n,(Path(import_dir)/n).read_bytes()) for n in PINS}
    else:
        locks=json.loads(ENVELOPE.read_text())
    need(set(locks)==set(PINS),'Expected 3 original ZIPs')
    names=set()
    with tempfile.TemporaryDirectory(prefix='seat-ost-input-') as folder:
        staging=Path(folder)
        for name,record in locks.items():
            need(record['sha256']==PINS[name],'Wrong input lock')
            data=bytearray()
            for row in record['members']:
                member=row['path']; p=PurePosixPath(member)
                need(not p.is_absolute() and '..' not in p.parts and member not in names and '\\' not in member,'Bad member '+member)
                names.add(member)
                if not import_dir:
                    path=SOURCE/member
                    need(path.is_file() and not path.is_symlink() and sha(path)==row['sha256'],'Input hash '+member)
                    data+=unpack(row['header'])+zlib.compress(path.read_bytes(),6)[2:-4]
            data=(Path(import_dir)/name).read_bytes() if import_dir else data+unpack(record['directory'])
            need(digest(data)==PINS[name],f'Input ZIP mismatch {name}. Verify unmodified archives with --archives.')
            with zipfile.ZipFile(io.BytesIO(data)) as z:
                entries=checked(z)
                need([x.filename for x in entries]==[r['path'] for r in record['members']],'ZIP member list')
                z.extractall(staging)
            print('ZIP OK',name,PINS[name])
        need(len(names)==36 and len(list(staging.glob('game-ready/*.m4a')))==16 and len(list(staging.glob('originals/*.mp3')))==16,'Missing originals')
        for row in csv.DictReader((staging/'measurements.csv').open()):
            name=row['game_file']; cue=row['cue_id']
            need((staging/'originals'/f'{cue}_{Path(name).stem}.mp3').is_file() and (staging/'game-ready'/name).is_file(),'Missing pair '+cue)
        if import_dir:
            need(not SOURCE.exists() and not ENVELOPE.exists(),'Refuse to overwrite imported material')
            shutil.copytree(staging,SOURCE)
            ENVELOPE.write_text(json.dumps(locks,indent=2)+'\n')
        need({p.relative_to(SOURCE).as_posix() for p in SOURCE.rglob('*') if p.is_file()}==names,'Input listing')
        for path in names:
            need(sha(staging/path)==sha(SOURCE/path),'Unpacked content differs '+path)
    print('AC-15 | 3/3 SHA-256, 16 MP3s, 16 game-ready AACs, 4 records. CRC and staging bytes checked.')

def baseline():
    need(sha(DB)=='cc0f66169fcd478736de8d98564b46223828d1460f8c19ed4d631394698ea0ec','Original catalog pin')
    old=json.loads(DB.read_text())
    need(len(old)==22,'Catalog must contain 22 cues')
    return old

def snapshot():
    need(not V1.exists(),'Refuse to rewrite v1')
    old=baseline()
    for k,r in old.items():need(sha(DRIVE/Path(r['file']).name)==r['sha256'],k)
    V1.mkdir(parents=True)
    for k,r in old.items():shutil.copyfile(DRIVE/Path(r['file']).name,V1/Path(r['file']).name)
    print('22 Build 6 v1 files verified and archived without changing the app.')

if __name__=='__main__':
    import argparse
    cli=argparse.ArgumentParser()
    cli.add_argument('--archives',type=Path,help='One-time import of the three pinned ZIPs')
    args=cli.parse_args()
    verify(args.archives)
    if args.archives: snapshot()
