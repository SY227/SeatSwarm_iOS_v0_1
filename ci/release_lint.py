"""Build 9 policy, including negative controls for the release-only checks."""
import ast
from pathlib import Path
import re
import sys
import json
import clarity_lint as cl
import release_store as store
import evidence
import release_identity
from hashlib import sha256

ROOT = Path(__file__).resolve().parents[1]
GAME = 'app/Render/Gameplay/'
scene = cl.CODE[GAME+'RideScene.swift']
stress = cl.CODE['app/Debug/StressRoom.swift']


def expect(ok, description):
    if not ok:
        raise ValueError(description)


def function(code, name):
    start = re.search(r'\bfunc\s+'+name+r'\s*\(',code)
    expect(start, 'Missing '+name)
    return cl.block(code, code.index('{',start.end()))


def clock(a=scene, b=stress):
    frame = function(a, 'update')
    crowd = function(b, 'update')
    for body in (frame, crowd):
        expect(body.count('FrameStamp(') == 1 and 'FrameStamp(currentTime, tick:' in body,
               'Untrusted frame input')
        expect(not re.search(r'systemUptime|CACurrentMediaTime|DispatchTime\.now\(\).*FrameStamp',body),
               'Callback time cannot enter a frame profile')
    expect(a.count('profileClock?.append(stamp)') == 1 and
           b.count('stamps.append(FrameStamp(currentTime,') == 1, 'Frame capture path')
    for file, code in cl.CODE.items():
        if file.startswith('app/'):
            expect(not re.search(r'FrameStamp\(\s*(?!currentTime\b)[^\s)]',code),file+' frame source')
    expect('self.frame = currentTime' in cl.CODE['app/Debug/ClarityTiming.swift'], 'FrameStamp initializer')


def artwork(a=scene):
    hot = ''.join(function(a, name) for name in ['update','advance','react','redraw'])
    for f in ['RiderSigns','Cabin','NeighbourRing','RiderFeel']:
        hot += cl.CODE[GAME+f+'.swift']
    expect(not re.search(r'Art\s*\.\s*(?:load|painting)\s*\(|UIGraphicsImageRenderer\s*\(',hot),
           'Decoder or renderer in hot path')
    warm = cl.CODE[GAME+'Prewarm.swift']
    expect('SKTexture.preload' in warm and 'RiderSigns.prewarm' in warm and
           'prewarm.prepare(bus)' in function(a,'reset') and 'prewarm.ready' in function(a,'update'),
           'Missing entry barrier')
    note = cl.CODE['app/Render/Story/RideNote.swift']
    controller = function(cl.CODE['app/RideController.swift'], 'presentPage')
    expect('note.prepareDetails(game.bus)' in controller and
           'RuleReadout(room, selected: rider)' in function(note, 'prepareDetails'),
           'Cold rider details on the first selection')
    expect('tools(paired,' in function(note, 'prepareDetails') and
           'toolCache[id]?[mode]' in function(note, 'tools'), 'Cold controls on the first undo')
    for source in (a, stress):
        expect('phases.afterUpdate()' in function(source, 'update') and
               'phases.afterActions()' in function(source, 'didEvaluateActions') and
               'phases.finish()' in function(source, 'didFinishUpdate'), 'Incomplete scene measurement')


def audio(src=cl.CODE['app/Audio/BusAudio.swift']):
    body = function(src,'observe')
    expect('latest.offer(room)' in body and 'latest.take(token)' in body and
           not re.search(r'\bsend\s*[(\{]',body),'Per-frame audio dispatch')
    expect('prepareCues()' in src and 'CueDeadline.stale' in src and 'sound.land(since:' in scene,
           'Pool or landing deadline missing')
    retire = function(src,'retire')
    expect('player.prepareToPlay()' in retire and 'guard !player.isPlaying' in retire and
           'voices[old]?.stop()' not in src, 'Cold take after normal completion or preemption')


def matrix(source=None):
    if source is None:
        source = (ROOT/'.github/workflows/clarity.yml').read_text()
    job = source.split('\n  store:\n')[1].split('\n    steps:')[0]
    targets = re.findall(r'^\s*- ios: "([^"]+)"',job,re.M)
    expect(targets == list(store.TARGETS) == ['26.2','newest','26.5'], 'StoreKit matrix drift')
    expect('ci/release_store.py "${{ matrix.ios }}"' in source and 'continue-on-error' not in source,
           'Runtime selection must check each outcome')
    for i in range(3,6):
        expect(not store.permits('newest',(27,0),(26,i)), 'Known issue runtime as blocker')
    expect(store.permits('newest',(26,6),(26,6)) and not store.permits('newest',(26,5),(27,0))
           and store.permits('26.5',(26,6),(26,5)), 'Runtime policy')


def lanterns(src=None):
    if src is None:
        src = (ROOT/'tools/lanterns_holdout.py').read_text()
    code = ast.unparse(ast.parse(src))
    expect(not re.search(r'(?i)epsilon|tolerance|skip_?list|isclose|skip_?stop',code),'Lantern bypass')
    expect('4 * tied >= len(trials)' in code and 'tick = schedule(stage, frozen)' in code and
           'nearby == {tick}' in code and 'exceptions == gates' in code and
           "row['silver_or_better_pct_B'] >= 85" in code,'Missing typed gate guard')
    expect('35 <= ' in code and ' <= 75' in code,'Lantern target drift')


def words():
    cl.numerals()
    cl.copy_limits()
    cl.speech()


def freeze():
    record = ROOT/'docs/evidence/release/build8.sha256'
    expect(cl.file_digest(record)=='684d82010539bc8deb91497e05f335f6a77752d44b1c2c78a131fe13b2c775df',
           'Untrusted baseline')
    pinned = {k:v for v,k in (line.split('  ',1) for line in record.read_text().splitlines())
              if k.startswith(cl.PINNED) or k in cl.PINNED_FILES}
    cl.freeze()
    for name, before in pinned.items():
        path = ROOT/name
        if name == 'content/stages/cafe/09.json':
            stage = json.loads(path.read_bytes())
            gate = stage['lanterns']['bar'].pop('gate')
            expect(gate=={'event':{'tick':1200}},'Wrong scripted gold gate')
            target = (json.dumps(stage,ensure_ascii=False,indent=2)+'\n').encode()
            expect(sha256(target).hexdigest()==before,'Other stop 9 changes')
        else:
            expect(cl.file_digest(path)==before, 'Build 8 freeze '+name)
    release_identity.check()


def ethics():
    cl.ethics()
    evidence.lint(ROOT)


def negative_controls():
    workflow=(ROOT/'.github/workflows/clarity.yml').read_text()
    for fn,arg in [
        (clock,scene.replace('FrameStamp(currentTime','FrameStamp(CACurrentMediaTime()')),
        (artwork,scene.replace('session.dispatch(pending)','Art.load("")')),
        (audio,cl.CODE['app/Audio/BusAudio.swift'].replace('latest.offer(room)','send { room }')),
        (matrix,workflow.replace('ios: "newest"','ios: "26.4"')),
        (lanterns,(ROOT/'tools/lanterns_holdout.py').read_text()+'\nepsilon = .15\n')
    ]:
        try:
            fn(arg)
        except ValueError:
            continue
        raise ValueError('Accepted invalid '+fn.__name__)


if __name__=='__main__':
    errors = []
    for i,fn in enumerate([clock,artwork,audio,matrix,lanterns,words,freeze,ethics],1):
        try:
            fn()
            print(f'RL-{i} PASS {fn.__name__}')
        except (ValueError,OSError,KeyError,IndexError) as error:
            errors.append(f'RL-{i} FAIL {error}')
    if errors:
        sys.exit('\n'.join(errors))
    negative_controls()
