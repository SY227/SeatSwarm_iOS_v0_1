"""D46–52. Decode each file from disk. Treat D-major estimates as a screen, not an ear check."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import csv, io, json, os, subprocess
import key_check, loop_check, sting_cut
from inputs import DOC, DRIVE, SOURCE, V1, V2, baseline, need, sha
from panel import STINGS, PLAYED

REF=baseline()
NAMES={i:Path(x['file']).name for i,x in REF.items()}
SLOT={i:int(x['bars']*180/x['bpm']) for i,x in REF.items()}
SYNC=[i for i in NAMES if SLOT[i]==96]
OFFSET={i:sting_cut.offsets()[Path(NAMES[i]).stem[6:]] for i in STINGS}
SHEET=DOC/'measurements.csv'
LABELS=tuple('INV-'+str(i) for i in range(123,130))
def table(lines):
    f=io.StringIO()
    writer=csv.DictWriter(f,fieldnames=list(lines[0]),lineterminator='\n')
    writer.writeheader()
    writer.writerows(lines)
    return f.getvalue()

def identify(paths):
    def decode(item):
        k,path=item
        result=loop_check.analyze(path)
        estimates=key_check.analyze(path)
        return k,dict(sha256=sha(path),**result,**estimates)
    with ThreadPoolExecutor(max_workers=4) as pool:
        return dict(pool.map(decode,paths.items()))

def group_ok(stats):
    if not all(i in stats for i in SYNC):return False
    spans={(round(stats[k]['duration_s']*32000),round(stats[k]['decoded_s']*32000)) for k in SYNC}
    return spans=={(3072000,3072000)}

def render_measures(baseline_only=False):
    sources={'v1':DRIVE if baseline_only else V1,'input':SOURCE/'game-ready'}
    if not baseline_only:sources['edit']=V2
    paths={(panel,k):folder/name for panel,folder in sources.items()
           for k,name in NAMES.items() if not (panel=='input' and k in STINGS)}
    computed=identify(paths)
    rows={v:{k:r for (p,k),r in computed.items() if p==v} for v in sources}
    floor=min(rows['v1'][k]['share'] for k in rows['input'])
    print('INV-125 calibrated minimum D-major share %.5f over 16 matched v1 cues.' % floor)
    for panel,items in rows.items():
        sync=group_ok(items)
        folder=sources[panel]
        for k,d in items.items():
            g=loop_check.gates(d,SLOT[k],rows['v1'][k]['lufs'])
            d['corr']=''
            if k in STINGS:
                d['corr']=round(loop_check.quote(folder/NAMES[STINGS[k]],folder/NAMES[k],OFFSET[k]),6)
                g['INV-129']=d['corr']>.6 and g['INV-126'] and d['tail_dbfs']>-100
            g['INV-127']=sync if k in SYNC else True
            g['INV-125']=d['key']=='D major' and d['share']>=floor
            d['gates']={lid:('PASS' if g[lid] else 'FAIL') if lid in g else 'N/A' for lid in LABELS}
            if k not in SYNC:d['gates']['INV-127']='N/A'
            if k in STINGS:d['gates']['INV-128']='N/A'
            if panel=='v1': d['gates']['INV-125']='REFERENCE'
        print(panel, len(items),'files', ', '.join(f'{x} {sum(d["gates"][x]=="PASS" for d in items.values())}/{sum(d["gates"][x] in ("PASS","FAIL") for d in items.values())}' for x in LABELS))
        if panel!='input':
            pair=loop_check.opening_mix(folder/NAMES['01'],folder/NAMES['04'])
            print(panel,'04 over 01',pair)
            need(pair['pass'],'04 over 01 mix outside limits')
    return rows,floor

def lines(rows):
    results=[]
    for name,items in rows.items():
        for k,d in items.items():
            entry=dict(panel=name,cue_id=k,game_file=NAMES[k],target_s=SLOT[k])
            for x,v in d.items():
                if x!='gates':entry[x]=round(v,7) if isinstance(v,float) else v
            results.append(entry|d['gates'])
    return results

def compare(metric,old):
    # Hardware and codec builds can differ at the last few decimal places.
    # Raw limits and classifications are independently recomputed before comparison.
    tol={'lufs':.15,'true_peak_dbtp':.2,'dmajor_corr':.002,'share':.001,
         'p999':.0001,'step':.0001,'corr':.002,'duration_s':.00005}
    for key in ('head_dbfs','edge_dbfs','tail_dbfs'):tol[key]=.3
    need(len(metric)==len(old),'Changed number of measured files')
    for row,saved in zip(metric,old):
        need(row.keys()==saved.keys(),'Measurement fields')
        for name,val in row.items():
            before=saved[name]
            if name in tol and before and val!='':
                ok=abs(float(before)-float(val))<=tol[name]
                if name in ('head_dbfs','edge_dbfs') and float(val)<-80 and float(before)<-80:ok=True
            else:ok=str(val)==before
            need(ok,f'Stale {row["panel"]} {row["cue_id"]} {name}: {before} -> {val}')

def check_meters(candidates,record=False):
    actual=lines(candidates)
    if record:SHEET.write_text(table(actual))
    compare(actual,list(csv.DictReader(SHEET.open())))
    for i,row in candidates['v1'].items():
        need('FAIL' not in row['gates'].values(),'Invalid v1 reference '+i)
    print('All 60 measured rows agree with their digests and the independent meter limits.')

def catalog():
    scored={r['cue_id']:r for r in csv.DictReader((SOURCE/'measurements.csv').open())}
    takes=list(csv.DictReader((SOURCE/'takes.csv').open()))
    need(set(scored)==set(NAMES)-set(STINGS) and len(takes)==64,'Expected 16 selected takes, 64 logged')
    need(len(set(r['suno_song_url'] for r in takes))==64,'Duplicate take URL')
    for k,r in scored.items():
        group=[v for v in takes if v['cue_id']==k]
        keeper=[v for v in group if v['status']=='keeper']
        need(sorted(v['take'] for v in group)==list('ABCD') and len(keeper)==1,'Four takes required '+k)
        need(keeper[0]['suno_song_url']==r['url'] and keeper[0]['take']==r['take'] and
             r['game_file']==NAMES[k] and float(r['target_s'])==SLOT[k],'Wrong keeper '+k)
    cues=(SOURCE/'suno-cues.md').read_text()
    for phrase in ('D5 B4 G4','F#4 A4','B4 D5 F#5','A4 C#5','G5 B4 G4','F#5'):
        need(phrase in cues,'D46 missing '+phrase)
    return scored

if __name__=='__main__':
    import integration_scope
    from inputs import LOG,verify
    verify()
    integration_scope.check(baseline=True)
    catalog()
    rows,floor=render_measures(True)
    (LOG/'baseline.csv').write_text(table(lines(rows)))
    print('Baseline: installed originals only. No source selector or listening register in db0c63a.')
    for i,r in rows['input'].items():
        print(i,NAMES[i],r['duration_s'],r['key'],r['share'],r['edge_dbfs'],
              'failed',','.join(k for k,v in r['gates'].items() if v=='FAIL'))
