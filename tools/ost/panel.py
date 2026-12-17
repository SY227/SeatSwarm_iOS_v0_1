"""Listening records are decisions on exact assets, never automatic approvals."""
from datetime import date
import csv, io
from inputs import baseline, sha, DOC, SOURCE, DRIVE, V2, need, Path

FIELDS='test_id cue_id version sha256 listener device date result notes'.split()
STINGS={'04':'03','07':'06','10':'09','13':'12','16':'15','19':'18'}
PLAYED={'06','07','12','13','18','19'}
SHEET=DOC/'listening.csv'

def blanks():
    rows=[]
    def row(test,k,v,fp):
        rows.append(dict.fromkeys(FIELDS,'')|dict(test_id=test,cue_id=k,version=v,sha256=sha(fp)))
    for k,s in baseline().items():
        name=Path(s['file']).name
        if k not in STINGS:
            for test in ('LT-7','LT-9'):
                row(test,k,'original',SOURCE/'game-ready'/name)
                row(test,k,'edit',V2/name)
        if k in STINGS:row('LT-7',k,'edit',V2/name)
        if k in PLAYED:row('LT-8',k,'edit',V2/name)
        for v in ('edit-headphones','edit-speaker'):row('LT-10',k,v,V2/name)
        row('D36',k,'edit',V2/name)
    row('LT-11','ALL','installed',DRIVE/'manifest.json')
    return rows

def save():
    need(not SHEET.exists(),'Keep the previous listening sheet. Archive it explicitly before creating another.')
    with SHEET.open('x',encoding='utf8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=FIELDS,lineterminator='\n')
        w.writeheader();w.writerows(blanks())

def validate(path=SHEET):
    with path.open(encoding='utf-8-sig',newline='') as f:
        rd=csv.DictReader(f,strict=True)
        need(rd.fieldnames==FIELDS,'Panel columns')
        rows=list(rd)
    expected=blanks()
    def key(r):return tuple(r[k] for k in FIELDS[:4])
    need(sorted(map(key,rows))==sorted(map(key,expected)),'Listening tests or hashes missing, stale or duplicated')
    table={k:[] for k in [*baseline(),'ALL']}
    for r in rows:
        need(set(r)==set(FIELDS) and all(isinstance(v,str) for v in r.values()),'Incomplete CSV')
        need(r['result'] in ('','PASS','FAIL'),'Invalid listening result')
        if r['result']:
            need(r['device'].strip() and r['listener'].strip() and date.fromisoformat(r['date']),'Missing listening evidence')
            if r['test_id'] in ('D36','LT-7'):
                need('simon' in r['listener'].lower(),"Simon’s decision required")
        table[r['cue_id']].append(r)
    return table

if __name__=='__main__':
    save()
    print('Blank listening sheet',sum(map(len,validate().values())))
