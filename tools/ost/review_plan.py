"""Build an offline Drive export from a separately supplied listening sheet.

The game, original decision sheet and released manifest are never overwritten.
A single explicit v1 request can restore its paired sting/lead. This checks a
future plan only. Existing OST release and device checks still apply.
"""
import argparse, json, re, sys
from pathlib import Path
from inputs import ROOT, need, verify
import integration_metrics as m
import integrate as app
import integration_scope
import panel

def switch(choices,cue,version):
    need(cue in choices,'Unknown cue '+cue)
    choices[cue]=app.Source(version).value
    for child,parent in panel.STINGS.items():
        if cue in (child,parent):
            choices[child]=choices[parent]=choices[cue]

def build():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--sheet',type=Path,default=panel.SHEET)
    cli.add_argument('--set',action='append',default=[],metavar='03=v1')
    cli.add_argument('--output-name',default='review-plan')
    a=cli.parse_args()
    need(re.fullmatch('[a-zA-Z0-9_-]+',a.output_name),'Choose a new folder name under dist')
    dest=ROOT/'dist'/a.output_name
    need(not dest.exists(),'Use a fresh output folder')
    verify()
    integration_scope.check()
    original=json.loads(app.MANIFEST.read_text())
    data=app.read_stats()
    app.lint(original,data)
    choices={i:row['source'] for i,row in app.by_id(original).items()}
    for s in a.set:switch(choices,*s.split('=',1))
    sheet=panel.validate(a.sheet)
    proposed=app.canonical(data,choices,sheet)
    plan=app.enforce(app.by_id(proposed))
    measured,threshold=m.render_measures()
    m.check_meters(measured)
    approved=app.enforce(app.by_id(app.canonical(measured,choices,sheet)))
    need(approved==plan,'Measured gates disagree with export')
    dest.mkdir(parents=True)
    hashes=app.materialize(plan,dest/'Drive')
    need(all(hashes[r.game_file]==r.installed_sha256 for r in plan.values()),'Fallback triggered, inspect plan')
    (dest/'selection.json').write_text(json.dumps(proposed,ensure_ascii=False,indent=2)+'\n')
    print('Isolated review export only.',dest)

if __name__=='__main__':
    try:build()
    except (ValueError,KeyError,OSError) as e:sys.exit('Review plan refused: '+str(e))
