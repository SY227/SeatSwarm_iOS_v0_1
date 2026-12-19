"""Build 17 policy, including negative controls for the release-only checks."""
import ast
from pathlib import Path
import re
import sys
import json
import clarity_lint as cl
import release_store as store
import evidence
import build10_scope
import ost_approval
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
    phase_one = build10_scope.check()
    for name, before in pinned.items():
        if phase_one.get(name) == before:
            continue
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


def concurrency(source=None):
    files = sorted(p for p in (ROOT/'.github/workflows').iterdir() if p.suffix in ('.yml', '.yaml'))
    expect(len(files) >= 5, 'Missing workflow')
    condition = "${{ github.event_name == 'push' || github.event_name == 'pull_request' }}"
    expected = "${{ github.workflow }}-${{ github.event_name }}-${{ github.ref }}-" + (
        "${{ (github.event_name == 'push' || github.event_name == 'pull_request') && 'latest' || github.run_id }}")
    for text in ([source] if source is not None else [p.read_text() for p in files]):
        expect(len(re.findall(r'^concurrency:',text,re.M))==1, 'Expected workflow-level concurrency')
        block=text.split('\nconcurrency:\n',1)[-1].split('\n')[:2]
        expect(block==['  group: '+expected, '  cancel-in-progress: '+condition],
               'Only superseded runs for the same push or pull request may be cancelled')


def settlement(source=None):
    text = cl.CODE['app/PassStore.swift'] if source is None else source
    body = text.split('#else',1)[1]
    owner = ' '.join(function(body,'settle').split())
    finish = re.compile(r'\.\s*finish\s*\(\s*\)')
    expect(len(finish.findall(text)) == 1 and 'await receipt.finish()' in owner,
           'Full Journey needs exactly one settlement owner')
    expect(owner.startswith('guard case .verified(let receipt) = result, receipt.productID == Self.productID, '
                            'receipt.productType == .nonConsumable else { return } apply(receipt)'),
           'Only a matching verified entitlement may be applied and finished')
    for name in ('start','observeUpdates','refresh','request'):
        block = function(body,name)
        expect(re.search(r'await (self\.)?settle\(',block),name+' bypasses settlement')
    expect('Transaction.unfinished' in function(body,'start') and
           'Transaction.currentEntitlements' in function(body,'refresh') and
           'Transaction.updates' in function(body,'observeUpdates'), 'Incomplete StoreKit delivery paths')
    for file,code in cl.CODE.items():
        if file.startswith('app/') and file!='app/PassStore.swift':
            expect(not re.search(r'\bimport StoreKit\b',code),file+' second StoreKit owner')


def unchanged_tests(test=None):
    tests = (ROOT/'SeatSwarmStoreTests/PassStoreTests.swift').read_text() if test is None else test
    observed = ' '.join(function(tests,'settled').split())
    expect(sha256(observed.encode()).hexdigest() == 'fd0e6d8fd0ce4528fb5aef11449e355dc644646f5d34a297ca63d68c61b41da4',
           'Build 9 observation bound, failure or unfinished test changed')
    expect('.finish()' not in tests and 'testUnfinishedAtLaunchIsSettled' in tests and
           'testRefreshFinishesVerifiedEntitlement' in tests, 'Missing or contaminated hosted evidence')
    for workflow in ('unlock','clarity','verify'):
        text=(ROOT/f'.github/workflows/{workflow}.yml').read_text()
        expect(not re.search(r'continue-on-error\s*:|\bretry\b|test-iterations|retry-tests-on-failure',text,re.I),
               'CI cannot suppress failures or retry a failing suite')
    for script in ('ci/clarity_store.py','ci/unlock-mac.sh','ci/performance.sh','ci/stress.sh','ci/mac-qa.sh'):
        src=(ROOT/script).read_text()
        expect(not re.search(r'retry-tests-on-failure|\buntil\s+.*(?:xcodebuild|make (?:performance|stress))',src),
               'Unexpected rerun in '+script)


def measured_work(code=None):
    work = (ROOT/'ci/frame_work.py').read_text() if code is None else code
    parsed = ast.unparse(ast.parse(work))
    expect('FrameWork.json' in work and 'CLOCK_THREAD_CPUTIME_ID' in work
           and 'len(rows) != len(times) - 1' in parsed and 'covered != row[\'appMS\']' in parsed,
           'Frame evidence must cover every interval')
    expect('sorted((row.app for row in samples))' in parsed and 'max(app)' in parsed
           and 'self.p95 > 16.7 or self.peak > 33' in parsed, 'Incomplete or relaxed CPU budget')
    for kind in ('stress','performance'):
        expect('frame_work.check(' in (ROOT/f'ci/{kind}.py').read_text() and
               'cp "$documents/FrameWork.json"' in (ROOT/f'ci/{kind}.sh').read_text(), 'Missing '+kind+' capture')
    report=(ROOT/'ci/release_metrics.py').read_text()
    expect(all(x in report for x in ('FrameWork.json','frame_work.validate(stamps, work)',
                                     'frame_work.grade(samples)','summary.require_budget')), 'Missing CPU gate')
    clock = cl.SWIFT['app/Debug/ClarityTiming.swift']
    expect(all(x in clock for x in ('clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)',
                                      'SKView render preparation','FrameWork.json','Main between callbacks')),
           'CPU trace missing render preparation or inter-frame activity')


def generated_boards(code=None):
    code = cl.CODE if code is None else code
    route=code['stageio/CommuterRoute.swift']
    expect('case rush(RushWave)' in route and 'case remix(VerifiedRemix)' in route and
           '.verifiedWave(' in route and 'StageCatalog.verifiedRemix(' in route,
           'A playable mode must carry a verified board')
    expect('VerifiedRemix.verified(' in code['stageio/Remix.swift'], 'Stage catalog must check the remix')
    for filename, method, output, guard, replay in (
        ('core/Rush.swift','verifiedWave','RushWave','let path = Solver.path(room, depth: bound)',
         'Self.reachesGoal(room, path: path, ticks: ticks)'),
        ('core/VenueRemix.swift','verified','VerifiedRemix','let moves = Solver.path(room, depth: 2)',
         'replay.reconstructed(stage: stage')):
        factory=' '.join(function(code[filename], method).split())
        factory=factory.replace('( ', '(').replace(' )',')')
        base=code[filename].split('struct '+output+' {',1)
        expect(len(base)==2 and 'private init(' in base[1].split('public func '+method)[0],
               'Missing private constructor for '+output)
        ctor='return '+output+'('
        expect(factory.count(ctor)==1 and guard in factory and replay in factory
               and factory.index(guard)<factory.index(replay)<factory.index(ctor)
               and 'else {' in factory[factory.index(replay):factory.index(ctor)],
               'Board must pass both solver and timed replay '+filename)
        expect(sum(len(re.findall(r'\b'+output+r'\s*\(',text)) for path,text in code.items()
                   if path.startswith(('core/','app/','stageio/','flow/')))==1,
               'Unexpected construction of '+output)
        expect(not re.search(r'\b(?:random|randomElement|shuffled|shuffle|arc4random)\s*\(',code[filename]),
               'Unseeded board construction')
    prepare=' '.join(function(code['app/RideController.swift'],'prepare').split())
    expect('choice.verified(in: catalog)' in prepare and 'self.commuter = verified' in prepare and
           prepare.count('canPlay(choice.venue)') == 2, 'Admission must recheck access after the proof')


def play_boundaries(code=None):
    code = cl.CODE if code is None else code
    cl.numerals()
    cl.ethics()
    ui=code['app/RideController.swift']
    access=' '.join(function(code['stageio/CommuterRoute.swift'],'available').split())
    expect(access=='entitlement.grantsAccess || (venue == .bus && busCleared)'
           and 'busCleared: journey.lanterns(for: 8) > 0' in ui, 'Free Bus availability drift')
    expect(ui.count('store.request(')==4 and 'commuter == nil' in function(ui,'presentPage')
           and 'daily: daily != nil' in ui,'Only the ticket and Settings may initiate a request')
    for path,src in code.items():
        if not path.startswith(('app/', 'core/', 'flow/', 'stageio/')):
            continue
        expect(not re.search(r'UNUserNotificationCenter|\bstreak|energyCooldown|refillLives|NKIssue|GKLeaderboard',src,re.I),
               'Disallowed retention mechanism '+path)
        if 'Daily' in path and path!='stageio/DailySeat.swift' or 'CommuterMenu' in path or 'StickerAlbum' in path:
            expect(not re.search(r'\b(?:purchase|entitlement|requiresPass|showPass|PassStore|StoreKit)\b',src),
                   'New paywall entry '+path)
    gauge=function(code['app/Render/Story/CompletionTicket.swift'],'gauge')
    expect(not re.search(r'\b(?:String|UILabel|CATextLayer|NSAttributedString|Text)\b|\.text\s*=',gauge),
           'Only printed marks in the Rush gauge')


def typed_haptics(code=None):
    code = cl.CODE if code is None else code
    owner = 'app/Render/Gameplay/HapticChoreographer.swift'
    native = re.compile(r'\b(?:UIImpactFeedbackGenerator|UINotificationFeedbackGenerator|UISelectionFeedbackGenerator)\b')
    for path,body in code.items():
        if path!=owner:
            expect(not native.search(body),'Ungated native feedback in '+path)
    expect(native.search(code[owner]),'Missing native haptic adapter')
    policy=' '.join(code['flow/Haptics.swift'].split())
    expect(policy.count('guard Ride.haptics, enabled, !replay else { return }')==2,
           'Preparation and delivery both require opt-in and live play')
    ride=' '.join(code[GAME+'RideScene.swift'].split())
    expect('enabled: preferences.haptics, replay: silentPlayback' in ride
           and 'game.stampTicket()' in code['app/RideController.swift'], 'Missing ride feedback policy')
    for event in ('lift','hoverValid','land','chainRipple','frownSoft','stamp'):
        expect('.'+event in policy and '.'+event in code[owner],'Missing event route '+event)
    expect(all(marker in ride for marker in ('haptics.stamped()', 'haptics.send(.hoverValid',
               'haptics.send(.lift', 'haptics.landed(sweep: effect.sweep', 'haptics.finishFrame(',
               'automated || measuring || playback != nil || profileClock != nil || view?.window == nil')),
           'Missing live event or playback guard')


def approved_audio(source=None):
    baseline=build10_scope.baseline()
    ost_approval.verify_inventory()
    original=build10_scope.PROOF/'frozen/app/Audio/AudioPolicy.swift'
    expect(build10_scope.digest(original)==baseline['app/Audio/AudioPolicy.swift'] and
           (ROOT/'app/Audio/AudioPolicy.swift').read_bytes().startswith(original.read_bytes()),
           'LatestSnapshot or CueDeadline changed')
    bus=cl.SWIFT['app/Audio/BusAudio.swift']
    expect('enum AudioMood' in cl.CODE['app/Audio/AudioPolicy.swift'] and all(token in bus for token in (
        'private var phrase = MusicPhrase()', 'let levels = StemMix(', 'levels.base', 'levels.color', 'levels.joy',
        '"duckAttack"', '"duckRelease"', '"mixUnsafe"')), 'Missing dynamic stem or ducking hooks')
    spans = (ROOT/'tests/regressions/ClaritySpans.py').read_text() if source is None else source
    rule=ast.unparse(ast.parse(spans))
    expect("p99 > 50 or max(samples) > 150 or report['counters']['staleCues']" in rule and
           'self.check(163, run, spans.audio, timing, concert)' in (ROOT/'ci/release_metrics.py').read_text(),
           'Live cue waits or drop check missing')
    expect('ci/clarity_audio.py' in (ROOT/'ci/upgrade_check.py').read_text() and
           'if a[0]>b[0] or a[1]>b[1]' in (ROOT/'ci/clarity_audio.py').read_text(),
           'Frown loudness guard missing')


def playback_unchanged():
    for file, expected in {
        'BusAudio.swift': '890b06148efb89f6ebf8b23f91a5cda5e7bbf52ee1035b905b68efc4e9259071',
        'AudioPolicy.swift': '577ad002eaf5ba1b46e3cd430931aa5feea42a3ed0a79b6ac4a20423351c506c',
    }.items():
        expect(build10_scope.digest(ROOT/'app/Audio'/file) == expected, 'D95 playback drift ' + file)
    approved_audio()
    upgrade = ast.unparse(ast.parse((ROOT/'ci/upgrade_check.py').read_text()))
    release = ast.unparse(ast.parse((ROOT/'ci/release_check.py').read_text()))
    expect("run('release', ['make', 'release-check']" in upgrade
           and "'ci/release_metrics.py'" in release
           and "run('loudness', PY + ['ci/clarity_audio.py']" in upgrade
           and 'art or mix or loud or feel' in upgrade,
           'INV-163 or INV-110 disconnected from upgrade-check')


def winning_cues(player=None):
    code = cl.SWIFT['app/Audio/BusAudio.swift'] if player is None else player
    runtime = (ROOT/'ci/ost_runtime.py').read_text()
    timing = cl.SWIFT['app/Debug/ClarityTiming.swift']
    expect(code.count('ClarityTiming.record("audioWait", since: requestedAt, cue:') == 2
           and 'for action in actions { action(self) }' in code and 'landing?.preempt(old)' in code
           and 'CueDeadline.stale(name, requestedAt: requestedAt, now: arrival)' in code
           and 'defer { sound.finishFrame() }' in scene, 'Missing timed winning delivery')
    expect('"cueTrace": cueTrace' in timing and '"audioWork": audioWork' in timing
           and 'report_cues(timing)' in runtime, 'Missing live per-cue evidence')


def pending_ownership(source=None):
    code = cl.CODE['app/PassStore.swift'] if source is None else source
    listener = function(code, 'observeUpdates')
    owner = function(code, 'settle')
    expect('guard await self.published(event) else { continue }' in listener and
           listener.index('self.published(event)') < listener.index('self.settle(event)'),
           'Approval must precede delivery')
    expect('Transaction.currentEntitlements' in function(code, 'published') and
           'Transaction.unfinished' in function(code, 'queued') and
           owner.count('if let existing = Self.finishes[key]') == 2 and
           'guard let receipt = item else { return }' in owner,
           'Missing verified unfinished receipt or ownership recheck')


def live_attribution(source=None):
    code = (ROOT/'ci/ost_runtime.py').read_text() if source is None else source
    expect(all(s in code for s in ('INV-203 frame {row.index} tick {row.tick}', 'row.app:.6f',
                                   'row.wall:.6f', 'row.named.items()', 'frame_work.grade(samples)')),
           'Live CPU failures need a frame, tick, wall, CPU and named spans')


def live_reuse(source=None):
    code = (ROOT/'ci/ost_rush.sh').read_text() if source is None else source
    expect(all(s in code for s in ('seat_concert_receipt', 'seat_install_product Release',
                                  'seat_install Release --profile', 'rush bus cafe theater wedding ferry concert'))
           and 'mktemp' not in code and 'xcodebuild clean' not in code, 'Expected Concert build reuse')


def full_gallery(required=None):
    names = evidence.REQUIRED if required is None else required
    screens = ('opening menu map settings bus cafe theater wedding ferry concert '
               'transition lanternNight quietRideHome rush remix postcard guideStill guideDrag guideLanded arriving viewLandmark wrongSide viewSunlight viewWater happy resetConfirm freshMenu').split()
    expect(names == {'Release-' + name + '.jpg' for name in screens}, 'Expected 27 Release screens')


def negative_controls():
    workflow=(ROOT/'.github/workflows/clarity.yml').read_text()
    for fn,arg in [
        (generated_boards,dict(cl.CODE,**{file:cl.CODE[file].replace('Solver.path(', 'unchecked(')}))
        for file in ('core/Rush.swift','core/VenueRemix.swift')
    ]+[
        (play_boundaries,dict(cl.CODE,**{'stageio/CommuterRoute.swift':
            cl.CODE['stageio/CommuterRoute.swift'].replace('&& busCleared','&& false')})),
        (play_boundaries,dict(cl.CODE,**{'app/Render/Story/CommuterMenu.swift':'let bad = UNUserNotificationCenter()'})),
        (typed_haptics,dict(cl.CODE,**{GAME+'RideScene.swift':'UIImpactFeedbackGenerator()'})),
        (typed_haptics,dict(cl.CODE,**{'flow/Haptics.swift':cl.CODE['flow/Haptics.swift'].replace('enabled, !replay','enabled')})),
        (approved_audio,(ROOT/'tests/regressions/ClaritySpans.py').read_text().replace('p99 > 50','p99 > 90')),
        (winning_cues,cl.SWIFT['app/Audio/BusAudio.swift'].replace('landing?.preempt(old)', 'false')),
        (live_attribution,(ROOT/'ci/ost_runtime.py').read_text().replace('row.index', '0')),
        (live_reuse,(ROOT/'ci/ost_rush.sh').read_text()+'\nxcodebuild clean\n'),
        (full_gallery,evidence.REQUIRED - {'Release-remix.jpg'}),
        (pending_ownership,cl.CODE['app/PassStore.swift'].replace('self.published(event)', 'true')),
        (concurrency,workflow.replace('cancel-in-progress:','cancel-disabled:')),
        (settlement,cl.CODE['app/PassStore.swift'].replace('.verified(let receipt)', '.unverified(let receipt)')),
        (unchanged_tests,(ROOT/'SeatSwarmStoreTests/PassStoreTests.swift').read_text().replace('0..<100','0..<200')),
        (measured_work,(ROOT/'ci/frame_work.py').read_text().replace('self.peak > 33','self.peak > 55')),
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
    checks=dict(enumerate([clock,artwork,audio,matrix,lanterns,words,freeze,ethics,concurrency,
                           settlement,unchanged_tests,measured_work],1))
    checks.update({13:typed_haptics,14:generated_boards,15:play_boundaries,16:approved_audio})
    checks.update({17:ost_approval.identity, 18:ost_approval.bundle_hygiene,
                   19:ost_approval.metadata_hygiene, 20:playback_unchanged,
                   21:winning_cues, 22:pending_ownership,
                   23:live_attribution, 24:live_reuse, 25:full_gallery})
    for i,fn in sorted(checks.items()):
        try:
            fn()
            print(f'RL-{i} PASS {fn.__name__}')
        except (ValueError,OSError,KeyError,IndexError) as error:
            errors.append(f'RL-{i} FAIL {error}')
    if errors:
        sys.exit('\n'.join(errors))
    negative_controls()
