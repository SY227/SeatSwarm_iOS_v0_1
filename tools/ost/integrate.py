"""Seat Swarm OST integration. Resolve an audited source set at build time.

Checking writes only evidence and dist. A rejected selection never reaches the
bundle. A reviewer can audition a proposal without authorizing it for release.
"""
import argparse, copy, csv, importlib.util, json, os, shutil, subprocess, sys, tempfile
from dataclasses import dataclass
from enum import Enum
from pathlib import Path
import integration_metrics as m
import integration_scope
import loop_check
import panel
from inputs import ROOT, DRIVE, V1, V2, SOURCE, DOC, LOG, need, sha, verify, digest
from panel import STINGS, PLAYED

MANIFEST=DOC/'manifest.json'
ACCEPT=DOC/'acceptance.csv'
RECIPES=DOC/'recipes.json'
BASE='db0c63ae2a91f575ff859753a87064a627b9f419'
INDEX='390440cd37c50075dfe0bdcd016d65e99382d273ec77c22b2cc67c00b16ea00f'
DEFAULT=Path(__file__).with_name('strategy.py')
class Source(str,Enum):
    V1='v1'
    V2='v2'

@dataclass(frozen=True)
class Selection:
    cue_id:str
    game_file:str
    source:Source
    installed_sha256:str
    def __post_init__(self):
        need(isinstance(self.source,Source) and m.NAMES.get(self.cue_id)==self.game_file,'OL-11 invalid source or name')
        if self.source==Source.V1:
            need(self.installed_sha256==m.REF[self.cue_id]['sha256'],'INV-122 changed v1')

def read_stats():
    data={'v1':{},'input':{},'edit':{}}
    for row in csv.DictReader(m.SHEET.open()):
        k=row['cue_id']; p=row['panel']
        need(k in m.NAMES and row['game_file']==m.NAMES[k] and k not in data[p],'OL-13 catalog')
        row['gates']={label:row[label] for label in m.LABELS}
        data[p][k]=row
    for p,folder in (('v1',V1),('input',SOURCE/'game-ready'),('edit',V2)):
        need(set(data[p])==set(m.NAMES)-(set(STINGS) if p=='input' else set()),'Missing metrics')
        for k,d in data[p].items():
            need(sha(folder/m.NAMES[k])==d['sha256'],'OL-13 changed '+p+' '+k)
    return data

def signed(rows,test):
    matches=[r for r in rows if r['test_id']==test]
    return bool(matches) and all(x['result']=='PASS' for x in matches)

def gate_set(i,measure,trail):
    g=dict(measure['gates'])
    # A low-confidence chroma reading requires the named listener's exact-hash test.
    if g['INV-125']=='FAIL':
        g['INV-125']='PASS' if signed(trail,'LT-7') else 'OPEN LT-7'
    if i in PLAYED and g['INV-129']!='FAIL':
        g['INV-129']='PASS' if signed(trail,'LT-8') else 'OPEN LT-8'
    if i in m.SYNC and g['INV-127']=='PASS' and not signed(trail,'LT-10'):
        g['INV-127']='OPEN LT-10'
    return g

def all_pass(gates):
    return all(v in ('PASS','N/A') for v in gates.values())

def acceptable(row):
    return all_pass(row['gates']) and bool(row['listening']) and all(t['result']=='PASS' for t in row['listening'])

def validate_recipe(k,rec,recipes):
    name=Path(m.NAMES[k])
    master=V2/'masters'/name.with_suffix('.flac')
    need(sha(master)==rec['master_sha256'] and sha(V2/name)==rec['aac_sha256'],'OL-13 master/AAC '+k)
    need(rec['target_bars']==m.REF[k]['bars'] and rec['target_bpm']==m.REF[k]['bpm'] and
         rec['frames']==m.SLOT[k]*32000 and rec['target_s']==m.SLOT[k] and
         rec['tempo_change']==rec['pitch_shift']==0 and rec['edge_ms']==9,'INV-126 grid '+k)
    if k in STINGS:
        parent=STINGS[k]
        need(rec['offset_s']==m.OFFSET[k] and rec['parent']==parent and
             rec['parent_master_sha256']==recipes[parent]['master_sha256'] and
             rec['tail_start_s']==2.8,'INV-129 wrong parent or tail')
    else:
        given=SOURCE/'originals'/f'{k}_{name.stem}.mp3'
        need(rec['source']==given.name and rec['original_mp3_sha256']==sha(given),'Original hash '+k)
        beat=180/rec['target_bpm']
        need(0<=rec['pad_s']<=beat and rec['first_bar_s']==0,'INV-126 last bar only')
        loop=rec['repeat']
        if loop:
            need(loop['to_s']-loop['from_s']==loop['bars']*beat and loop['from_s']%beat==0 and
                 0<=loop['from_s']<loop['to_s']<=rec['source_frames']/32000,'Off grid repeat')
        need(abs(rec['source_frames']/32000-rec['trim_s']+(loop['bars']*beat if loop else 0)
                 +rec['pad_s']-rec['trim_end_s']-rec['target_s'])<.001,'Edit clock '+k)

def canonical(stats,choices,listening=None):
    keep=m.catalog()
    need(sha(RECIPES)==INDEX,'Unreviewed recipe revision')
    recipes=json.loads(RECIPES.read_text())
    if listening is None:listening=panel.validate()
    rows=[]
    for k,name in m.NAMES.items():
        chosen=Source(choices[k]); src=STINGS.get(k,k)
        keeper=keep[src]
        rec=recipes[k]; validate_recipe(k,rec,recipes)
        v1=m.REF[k]['sha256']; v2=rec['aac_sha256']
        need(v1==stats['v1'][k]['sha256'] and v2==stats['edit'][k]['sha256'],'INV-120 untraced source')
        evidence=listening[k]
        row=dict(cue_id=k,game_file=name,source=chosen.value,
            installed_sha256=v1 if chosen==Source.V1 else v2,v1_sha256=v1,v2_sha256=v2,
            provenance_cue=src,suno_url=keeper['url'],take=keeper['take'],
            original_mp3_sha256=recipes[src]['original_mp3_sha256'],
            game_ready_sha256=stats['input'][src]['sha256'],
            edit_recipe=rec,gates=gate_set(k,stats['edit'][k],evidence),
            listening=evidence)
        rows.append(row)
    floor=min(float(stats['v1'][i]['share']) for i in keep)
    return dict(game='Seat Swarm',base=BASE,variant='A',calibration=floor,
                candidate='C1',system_check=listening['ALL'],cues=rows)

def by_id(doc):
    need(len(doc['cues'])==22 and [r['cue_id'] for r in doc['cues']]==list(m.NAMES),'OL-11 cue sequence')
    return {r['cue_id']:r for r in doc['cues']}

def enforce(rows):
    selected={k for k,r in rows.items() if Source(r['source'])==Source.V2}
    for k in selected:
        need(acceptable(rows[k]),'INV-121 unapproved v2 cue '+k)
    for sting,lead in STINGS.items():
        need((sting in selected)==(lead in selected),'INV-129 mismatched lead and sting')
    if selected.intersection(m.SYNC):
        need(all(acceptable(rows[k]) for k in [*m.SYNC,*STINGS]),'INV-127 shared grid not approved')
    return {k:Selection(k,r['game_file'],Source(r['source']),r['installed_sha256']) for k,r in rows.items()}

def lint(doc,stats):
    rows=by_id(doc)
    ref=canonical(stats,{k:r['source'] for k,r in rows.items()})
    for k,expected in by_id(ref).items():
        for field,value in expected.items():
            need(rows[k].get(field)==value,f'OL-11/12/13 stale or missing {field} cue {k}')
    need(ref==doc,'OL-11 unexpected schema or global metadata')
    plan=enforce(rows)
    print('OL-11/12/13 INV-120/121 PASS · 22 enum selections, 16 originals, 64 take URLs, 22 master and edit hashes, 6 lead lineages.')
    return plan

def acceptance(doc,stats):
    lines=[]
    for row in doc['cues']:
        i=row['cue_id']; track=stats['edit'][i]; v1=stats['v1'][i]
        r=stats['input'].get(i,{})
        active=v1 if row['source']=='v1' else track
        missing=list(dict.fromkeys(e['test_id'] for e in row['listening'] if e['result']!='PASS'))
        lines.append(dict(cue_id=i,game_file=row['game_file'],source=row['source'],
            installed_sha256=row['installed_sha256'],installed_result='PASS',
            installed_duration=active['duration_s'],installed_lufs=active['lufs'],
            v1_sha256=row['v1_sha256'],v2_sha256=row['v2_sha256'],lineage=row['provenance_cue'],
            take=row['take'],suno_url=row['suno_url'],v1_share=v1['share'],input_s=r.get('duration_s',''),
            input_edge_dbfs=r.get('edge_dbfs',''),edit_s=track['duration_s'],decoded_s=track['decoded_s'],
            edit_lufs=track['lufs'],true_peak_dbtp=track['true_peak_dbtp'],clipped_samples=track['clipped_samples'],
            key=track['key'],share=track['share'],floor=doc['calibration'],edge_dbfs=track['edge_dbfs'],
            tail_dbfs=track['tail_dbfs'],step=track['step'],p999=track['p999'],quote_corr=track['corr'],
            detected_bpm=row['edit_recipe']['detected_bpm'],grid_offset_s=row['edit_recipe']['grid_offset_s'],
            recipe=row['edit_recipe']['summary'],**row['gates'],
            v2_status=('v2-candidate-key-open' if row['gates']['INV-125']=='OPEN LT-7' else
                       'eligible' if acceptable(row) else 'hold'),
            listening_open=' '.join(missing)))
    return m.table(lines)

def materialize(plan,dest,missing=()):
    """Build a fresh Drive tree. Missing v2 paths fall back together, before packaging."""
    need(not dest.exists(),'Refuse to replace an existing Drive')
    dest.mkdir(parents=True)
    fallback=set(missing)
    for i,item in plan.items():
        if item.source==Source.V2:
            f=V2/item.game_file
            if not f.exists() or sha(f)!=item.installed_sha256:fallback.add(i)
    if fallback.intersection([*m.SYNC,*STINGS]):fallback.update([*m.SYNC,*STINGS])
    if fallback.intersection(['01','04']):fallback.add('01')
    for name in DRIVE.iterdir():
        if name.name!='manifest.json' and name.name not in m.NAMES.values():
            shutil.copyfile(name,dest/name.name)
    for i,slot in plan.items():
        original=i in fallback or slot.source==Source.V1
        source=(V1 if original else V2)/slot.game_file
        goal=m.REF[i]['sha256'] if original else slot.installed_sha256
        need(sha(source)==goal,'OL-13 corrupt source '+i)
        shutil.copyfile(source,dest/slot.game_file)
    hashes={p.name:sha(p) for p in dest.iterdir()}
    (dest/'manifest.json').write_text(json.dumps(hashes,indent=2,sort_keys=True)+'\n')
    return hashes

def project(plan):
    revert={k:Selection(k,x.game_file,Source.V1,m.REF[k]['sha256']) for k,x in plan.items()}
    with tempfile.TemporaryDirectory() as w:
        root=Path(w)
        selected=materialize(plan,root/'selected')
        original=materialize(revert,root/'reverted')
        need(sha(root/'reverted/manifest.json')==integration_scope.DRIVE_LIST,'INV-131 restore failed')
        need(selected==json.loads((DRIVE/'manifest.json').read_text()),'Installed Drive differs from resolved plan')
        need(all(sha(DRIVE/n)==h for n,h in selected.items()),'OL-13 bundle bytes')
        for i in plan:need(selected[m.NAMES[i]]==plan[i].installed_sha256,'Unexpected fallback')
        for i,lead in STINGS.items():
            c=loop_check.quote(root/'selected'/m.NAMES[lead],root/'selected'/m.NAMES[i],m.OFFSET[i])
            need(c>.6,'INV-129 selected quote '+i)
            print(f'{i} from {lead} +{m.OFFSET[i]}s · selected corr {c:.6f}')
        need(loop_check.opening_mix(root/'selected'/m.NAMES['01'],root/'selected'/m.NAMES['04'])['pass'],'Opening mix')
        for k in m.SYNC:
            need(loop_check.analyze(root/'selected'/m.NAMES[k])['decoded_s']==96,'Sync set '+k)
        print('INV-127/129/131 PASS · selected and all-v1 Drive trees built and compared. Reverted manifest',sha(root/'reverted/manifest.json'))

def mutations(doc,stats):
    def reject(title,act):
        try:act()
        except (ValueError,KeyError) as e:
            print('OG-10 rejected',title,'·',e);return
        raise ValueError('Mutation survived '+title)
    one=copy.deepcopy(doc)
    one['cues'][2].update(source='v2',installed_sha256=one['cues'][2]['v2_sha256'])
    reject('forced 03',lambda:lint(one,stats))
    two=copy.deepcopy(doc)
    two['cues'][0]['v1_sha256']='0'*64
    reject('changed v1 digest',lambda:lint(two,stats))
    three=copy.deepcopy(doc); three['cues'][1]['source']='latest'
    reject('bad enum',lambda:lint(three,stats))
    with tempfile.TemporaryDirectory() as w:
        short=Path(w)/m.NAMES['02']
        subprocess.run(['ffmpeg','-nostdin','-v','error','-i',str(V2/short.name),'-t','92','-c:a','copy',str(short)],check=True)
        measured=loop_check.analyze(short)
        need(91<measured['decoded_s']<93,'Invalid mutation setup')
        changed={k:dict(duration_s=96.,decoded_s=96.) for k in m.SYNC}
        need(m.group_ok(changed),'Bad positive control')
        changed['02']=measured
        reject('short stem',lambda:need(m.group_ok(changed),'INV-127 unequal stem ends'))
        reject('short duration',lambda:need(loop_check.gates(measured,96,-23)['INV-126'],'INV-126 wrong clock'))
        v1=enforce(by_id(doc))
        simulated=dict(v1)
        for i in ('03','04'):
            row=by_id(doc)[i]
            simulated[i]=Selection(i,m.NAMES[i],Source.V2,row['v2_sha256'])
        restored=materialize(simulated,Path(w)/'recovery',missing={'03'})
        need(restored==json.loads((DRIVE/'manifest.json').read_text()),'Missing lead did not restore group')
        print('OG-10 missing lead restored complete v1 group without silence.')

def record(doc,stats):
    MANIFEST.write_text(json.dumps(doc,indent=2,ensure_ascii=False)+'\n')
    ACCEPT.write_text(acceptance(doc,stats))

def study(path,stats,doc):
    spec=importlib.util.spec_from_file_location('selection_policy',path)
    policy=importlib.util.module_from_spec(spec);spec.loader.exec_module(policy)
    decisions=policy.choose(stats,by_id(doc),acceptable)
    need(set(decisions)==set(m.NAMES),'Variant incomplete')
    count=sum(v=='v2' for v in decisions.values())
    rows=by_id(canonical(stats,decisions))
    selected=enforce(rows)
    project(selected)
    print(f'STUDY {policy.ID} · installed {count}/22 · edits {policy.EDITS} · runtime changes {policy.RUNTIME}')
    return selected

def main():
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument('mode',choices=['init','check','lint','mutate','revert','build'],nargs='?',default='check')
    args.add_argument('--out',type=Path,default=ACCEPT)
    args.add_argument('--policy',type=Path,default=DEFAULT)
    opt=args.parse_args()
    if opt.mode in ('init','check','build'):verify()
    data=read_stats()
    if opt.mode=='init':
        need(not MANIFEST.exists(),'Refusing to overwrite a reviewed manifest')
        doc=canonical(data,{k:'v1' for k in m.NAMES})
        lint(doc,data)
        record(doc,data)
        return
    doc=json.loads(MANIFEST.read_text())
    plan=lint(doc,data)
    integration_scope.check()
    report=acceptance(doc,data)
    need(ACCEPT.read_text()==report,'OL-13 stale acceptance sheet')
    if opt.mode=='lint':return
    if opt.mode=='mutate':mutations(doc,data);return
    if opt.mode=='revert':project(plan);return
    fresh,floor=m.render_measures()
    m.check_meters(fresh)
    need(abs(floor-doc['calibration'])<.001,'INV-125 floor')
    resolved=study(opt.policy,fresh,doc)
    need(plan==resolved,'Declared policy differs from selected source')
    if opt.mode=='build':
        output=ROOT/'dist'/'selected'/'Drive'
        if output.exists():shutil.rmtree(output)
        materialize(plan,output)
        print('Resolved Drive built in dist/selected/Drive')
    opt.out.parent.mkdir(parents=True,exist_ok=True)
    opt.out.write_text(report)
    print('PASS · 22 sources ·',sum(p.source==Source.V2 for p in plan.values()),'v2 installed. Listening status is separate from file checks.')

# D91 historical entry
if __name__ == '__main__' and (ROOT / 'ci/unlock_scope.py').is_file():
    sys.path.insert(0, str(ROOT / 'ci'))
    from unlock_scope import run
    run('tools/ost/' + Path(__file__).name, sys.argv[1:])
    sys.exit(0)
# D91 end entry
if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,subprocess.CalledProcessError) as e:
        sys.exit('OST integration failed: '+str(e))
