"""Read the actual book, compare its pages to the score and inspect its links."""
import argparse
import ast
import csv
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unicodedata
import fitz

ROOT=Path(__file__).resolve().parents[2]
OST=ROOT/'docs/ost'
EVIDENCE=ROOT/'docs/evidence/ost-v2'
SOUND=ROOT/'app/Assets/Sound'
BOOK=OST/'SeatSwarm_Suno_Prompt_Book.pdf'
VENUES='bus cafe theater wedding ferry concert'.split()
ROLES=dict(opening='Title',base='Bed',color='Lead',sting='Sting',joy='Joy',
           lanternNight='Ending',quietRideHome='Ending')

def compact(s):
    return re.sub(r'\s+','',unicodedata.normalize('NFKC',s)).replace('−','-')

def pitches(s):
    return re.findall('[A-G]#?[0-7]',s)

def extract(file):
    with tempfile.TemporaryDirectory() as d:
        a,b=Path(d)/'book.txt',Path(d)/'book.xml'
        subprocess.run(['pdftotext','-layout',str(file),str(a)],check=True)
        subprocess.run(['pdftohtml','-q','-xml','-i','-hidden',str(file),str(b)],check=True)
        if 'Seat Swarm' not in a.read_text() or '<page ' not in b.read_text():
            raise ValueError('Missing readable text or page geometry')
    return fitz.open(file)

def inventory():
    # Use only production source and content. Exclude docs, build products and the proposed sound.
    groups=['content','tuning','flow','core','app','stageio','SeatSwarm.xcodeproj']
    files=sorted(p for group in groups for p in (ROOT/group).rglob('*')
                if p.is_file() and not {'.DS_Store','xcuserdata','project.xcworkspace','__pycache__'}.intersection(p.parts)
                and p.suffix!='.xcuserstate' and SOUND not in p.parents)
    return hashlib.sha256(b''.join(str(p.relative_to(ROOT)).encode()+b'\0'+hashlib.sha256(p.read_bytes()).digest()
                                  for p in files)).hexdigest()

def main(args):
    book=extract(args.book)
    output=[p.get_text() for p in book]
    page=list(map(compact,output))
    alltext=' '.join(output)
    baseline=args.baseline
    before=json.loads((EVIDENCE/'music-before.json').read_text())
    score=list(csv.DictReader((OST/'melody.csv').open()))
    entries={r['entry_venue']:j for j,r in enumerate(score) if r['entry_venue']}
    swift=(ROOT/'app/Audio/BusAudio.swift').read_text()
    checks=[]
    def check(code,ok,details):
        checks.append(bool(ok))
        print(('PASS' if ok else 'FAIL')+'  '+code+'  '+details)
        if not ok and not baseline:
            raise SystemExit(1)
    want=set(range(3,25))|{1,25,26,27,28,30,33,34}
    links=[link.get('page',-1) for link in book[2].get_links()]
    nav=all(2 in {x.get('page') for x in p.get_links()} for i,p in enumerate(book) if i!=2)
    toc=book.get_toc()
    matches=len(links)==len(want) and set(links)==want and nav and all(0<i<=len(book) for _,_,i in toc)
    checks_idx=[];biling=[];names=[];word_counts=[];bars_ok=[];foot=[];sentences=[]
    if not baseline and len(book)==27:
        check('OL-1 INV-100',False,'original 27-page edition lacks bars, seconds and cue levels on both surfaces. Use make ost-baseline for diagnostics.')
    if not baseline:
        from book import cues,quotes,energy,grid,parts_table
        assert (OST/"parts.csv").read_text()==parts_table()
        assert len(cues)==22 and len(book)==35
    for idx,item in before.items():
        j=int(idx)-1
        s=output[j+3]
        t=page[j+3]
        path='app/Assets/Sound/'+item['file']
        role=ROLES[Path(item['file']).stem.split('-')[0]]
        n,bpm=item['bars'],item['bpm']
        sec=int(n*180/bpm)
        dur=float(subprocess.check_output(['ffprobe','-v','error','-show_entries','format=duration',
                              '-of','csv=p=0',str(ROOT/path)]))
        foot.append(path in t and abs(dur-sec)<=.05 and compact(f'{n} bars · {sec} s') in t)
        en=t.split('SUNOSTYLES/ENGLISH')[-1].split('SUNO提示詞')[0]
        zh=t.split('SUNO提示詞/繁體中文')[-1].split('LISTENFOR/')[0]
        biling.append(bool(pitches(en)) and pitches(en)==pitches(zh) and '試聽重點' in t and '遊戲時刻' in t)
        moment=s.split('遊戲時刻')[-1].split('SUNO STYLES')[0].strip()
        words=moment[:next((i for i,l in enumerate(moment) if '\u3400'<=l<='\u9fff'),len(moment))]
        word_counts.append(len(words.split()))
        sentences.append(moment)
        if baseline:
            checks_idx.append(f'{n}bars' in page[2] and f'{sec}s' in page[2])
            names.append('六只' not in t)
        else:
            c=cues[j]
            meta=compact(f'{bpm} · D major · 3/4')
            marker=compact(f"{idx}{c['title']}{role}{meta}{n}/{sec}{c['e']}")
            checks_idx.append(marker in page[2] and compact(idx+c['title']+c['zt']) in t
                              and compact(f"{role} · {bpm} BPM · D major · 3/4 · {n} bars · {sec} s · LV {c['e']}") in t
                              and sum(1 for p in page[3:25] if compact(idx+c['title']+c['zt']) in p)==1
                              and c['short']==role and c['id']==idx and c['n']==n and c['bpm']==bpm)
            link=[x for x in book[2].get_links() if x.get('page')==j+3]
            matches &= bool(link and compact(c['title']) in compact(book[2].get_textbox(link[0]['from']+(-1,-2,1,2))))
            matches &= any((pn==j+4 and compact(c['title']) in compact(line)) for _,line,pn in toc)
            names.append(compact(c['town']) in t and compact(c['area']) in t and compact(c['tc']) in t
                         and '六只' not in t and compact(c['where']) in t)
            biling[-1] &= all(c[key] and compact(c[key]) in t for key in ('mo','zm','en','zh','ear','ze'))
            biling[-1] &= len(c['en'].split()) < 180 and c['en'].startswith('Instrumental ') and bool(pitches(c['en'].split('.')[0]))
            bars_ok.append(c['e']==energy(c) and c['i']==j+1 and len(c['mo'].split())<=12)
    check('OL-1 INV-100',all(checks_idx),f'complete index and page fields {sum(checks_idx)}/22 including bars, seconds, level')
    check('OL-2 INV-102',matches,f'{len(links)} index destinations, {len(toc)} outline entries, return links')
    check('OL-3 INV-106',all(biling),f'{sum(biling)}/22 paired prompts and ordered pitch tokens')
    check('OL-4 INV-113',all(names) and '六隻茶杯' in page[7],f'{sum(names)}/22 terminology checks including p.8 六隻茶杯')
    check('OL-5 INV-112','在96BPM' in page[25] and '六隻茶杯' in page[7],
          'p.26 Chinese sentence begins 在 plus tempo, p.8 measure word. Pixel and collision audit runs at the render gate.')
    check('OL-6 INV-101',all(foot),f'{sum(foot)}/22 footer files and durations within 0.05 s')
    old=re.compile(r'Preference\s*Seat\s*Swarm',re.I)
    docs=[ROOT/'docs/Verification-OST-v2.md',*OST.glob('*.md'),*OST.glob('*.txt')]
    check('OL-7 INV-119',not old.search(compact(alltext)) and all(not old.search(f.read_text()) for f in docs if f.exists()),
          'public game title')
    mood=not re.search(r'\b(?:dreamy|magical|epic|cinematic)\b',alltext,re.I)
    if not baseline:
        # Proof lock ties every number to the reviewed sources, not just to the text extraction.
        approved=json.loads((OST/'facts.json').read_text())
        mood &= approved['numbers']==numeric(output) and approved['sources']==sources()
        mood &= all(re.search(r'\d+ BPM',c['en']) and '3/4' in c['en'] and c['en'].endswith('.')
                    and re.search(r'beat|bar',c['en']) and re.search(r'loop|repeat|once',c['en'],re.I)
                    for c in cues)
    check('OL-8',mood and not baseline,'musical specificity, numeric register and provenance')
    contours=[]; errors=[]
    for v in VENUES:
        pos=entries[v]
        ix=VENUES.index(v)*3+6
        ref=score[pos:pos+2]
        pair=[r['tune_pitches'] for r in ref]
        played=[r[v+'_pitches'] for r in ref]
        p26=page[25]
        expected=compact(''.join(pair))
        found=expected in p26.replace('/','')
        for p in [page[ix-1],page[ix]]:
            for section in [p.split('SUNOSTYLES/ENGLISH')[-1].split('SUNO提示詞')[0],
                            p.split('SUNO提示詞/繁體中文')[-1].split('LISTENFOR/')[0]]:
                # Pitches of other simultaneous instruments can be interleaved.
                stream=iter(pitches(section))
                found &= all(x in stream for x in ' '.join(pair).split())
        if not baseline:
            found &= compact(''.join(played)) in p26.replace('/','')
        if not found:errors.append(v)
        if pair!=played:contours.append(v)
    chart=all(compact(row['chord']) in page[25] for row in score)
    if not baseline:
        chart &= all(compact(''.join(r)) in page[25] for r in grid)
    check('OL-9 INV-105',not errors and chart,'48-bar chart, D37 target and performed orders. Target mismatches = '+str(errors))
    if not baseline:
        import json as jlib
        rt=jlib.loads((ROOT/'tools/ost/routes.json').read_text())
        for i,g in enumerate(rt):
            for r in g['rows']:
                for tag in ['en','zh','files','play']:
                    assert compact(r[tag]) in page[28+i//2],(tag,r[tag])
                sentences.extend([r['en'],r['zh']])
    forbid=r'\b(streak|countdown|expiry|expiring|notification)s?\b|連勝|倒數|到期|推播'
    check('OL-10 INV-118',not re.search(forbid,' '.join(sentences),re.I),'no pressure or promotional sound triggers')
    stages={json.loads(p.read_text())['id']:json.loads(p.read_text())['venue'] for p in (ROOT/'content/stages').glob('*/*.json')}
    grouping=all(stages[i]==VENUES[(i-1)//8] for i in range(1,49))
    offsets=True
    for i,v in enumerate(VENUES):
        a,b=i*8+1,i*8+8
        offset=entries[v]*2
        grouping &= all(f'{a:02}–{b:02}' in page[k] for k in [4+3*i,5+3*i])
        offsets &= all(f'IN{offset//60}:{offset%60:02}' in page[k] for k in [4+3*i,5+3*i])
        offsets &= f'case .{v}: return {entries[v]}' in swift
    check('INV-103',grouping,'6 venues and 48 stop numbers checked')
    check('INV-104',offsets,'6 first visits checked against entryBar and master positions')
    mix=page[27] if len(page)>27 else ''
    check('INV-110',all(compact(x) in mix for x in ['−6 dB','46 ms','chain3','priority','0.38','0.52','0.82','0.48','0.18','0.42','0.61','0.28','2 cues','−28.1']),
          'mix, ducking, arbitration and staged frown. Audio thresholds checked independently.')
    if not baseline:
        story=' '.join((ROOT/x).read_text() for x in ['flow/StoryBook.swift','content/vignettes.json','docs/decisions.md','app/Render/Gameplay/RoomFurniture.swift'])
        coverage=all(c['anchor'] in story or c['anchor'] in (ROOT/'README.md').read_text()
                     or c['anchor'] in (ROOT/'docs/lanterns.md').read_text()
                     or any(c['anchor'] in f.read_text() for f in (ROOT/'content/stages').glob('*/*.json')) for c in cues)
    else:
        coverage=False
    check('INV-111',coverage and max(word_counts)<=12,f'story source anchors and ≤12 words, maximum {max(word_counts)}')
    check('INV-114',len(page)>=30 and all(x in ''.join(page[28:30]) for x in ('DailySeat','Stickeralbum','hmm.wav','stamp.wav')),
          'routing appendix. File-by-file audit follows.')
    check('INV-115',len(page)>=34 and 'LUFS' in page[30], 'per-file acceptance appendix present')
    check('INV-116',len(page)>=35 and 'LT-6' in page[-1],'take log and listening page')
    check('INV-117',bool(bars_ok) and all(bars_ok),'22 energies calculated from assigned parts and rhythm')
    check('INV-118/119',inventory()==(EVIDENCE/'game.sha256').read_text().strip()
          and 'capybara' in alltext.lower() and 'sticker album' in alltext.lower() and 'Daily Seat' in alltext,
          'conductor, album, Daily Seat. Game source, art, controls and content unchanged')
    print(f'{sum(checks)}/{len(checks)} book checks. Source TUNE differs from played quotes in {", ".join(contours)}.')
    if not all(checks):raise SystemExit(1)

def numeric(texts):
    return [re.findall(r'[0-9]+(?:[.][0-9]+)?',compact(p)) for p in texts]

def sources():
    paths=[OST/x for x in ['cues.json','melody.csv','acceptance.csv','routing.csv','parts.csv']]
    paths += [ROOT/'tools/ost'/x for x in ['book.py','typeset.py','routes.json','appendix.py','style.css']]
    return {p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}

# D91 historical entry
if __name__ == '__main__' and (ROOT / 'ci/unlock_scope.py').is_file():
    sys.path.insert(0, str(ROOT / 'ci'))
    from unlock_scope import run
    run('tools/ost/' + Path(__file__).name, sys.argv[1:])
    sys.exit(0)
# D91 end entry
if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('--book',type=Path,default=BOOK)
    p.add_argument('--baseline',action='store_true')
    main(p.parse_args())
