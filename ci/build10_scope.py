"""Project reviewed D77–D96 source and CI edits onto the pinned Build 9 tree."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROOF = ROOT / 'docs/evidence/build10'
PARENT = '758f624250ea7982611acc2462cd3112189d06c8'
PIN = '4d546bde4aa3874e95256d89d6badcfe5800efa529b337dbce29df5fb16eb6db'
OST = {'.github/workflows/ost.yml', '.github/workflows/ost-integration.yml'}
APPROVED = OST | {
    'app/PassStore.swift', 'SeatSwarm.xcodeproj/project.pbxproj',
    'app/Debug/ClarityTiming.swift', 'app/Render/Gameplay/RideScene.swift',
    'app/Debug/StressRoom.swift', 'app/Debug/Tour.swift',
    'app/Render/Story/RideNote.swift', 'app/Render/Story/CompletionTicket.swift',
    'app/Audio/BusAudio.swift', 'app/RideSession.swift',
}
# D83 is additive. No campaign JSON, art, sound or pricing files are editable.
UPGRADE = {
    'core/Mastery.swift', 'core/Rush.swift', 'core/VenueRemix.swift',
    'core/Stage.swift', 'core/Types.swift', 'core/Step.swift',
    'tuning/default.json', 'core/Ride.swift', 'flow/LandingFeel.swift',
    'flow/RideSnapshot.swift', 'stageio/CommuterRoute.swift', 'stageio/Remix.swift',
    'stageio/StickerAlbum.swift', 'stageio/DailySeat.swift', 'stageio/DailyDeck.swift',
    'app/RideController.swift', 'app/Render/Story/StoryControls.swift',
    'app/Render/Story/CommuterMenu.swift', 'app/Render/Story/DailyJournal.swift',
    'app/Render/Story/RideCards.swift',
    'flow/Peek.swift', 'flow/Keepsake.swift', 'flow/RiderMotion.swift', 'flow/Haptics.swift',
    'app/Render/Story/StoryLedger.swift', 'app/Render/Story/Postcard.swift',
    'app/Render/Gameplay/KeepsakeArt.swift', 'app/Render/Gameplay/Prewarm.swift',
    'app/Render/Gameplay/RoomFurniture.swift', 'app/Render/Gameplay/VenueLayers.swift',
    'app/Render/Gameplay/Cabin.swift', 'app/Render/Gameplay/RiderFeel.swift', 'app/Render/Gameplay/HapticChoreographer.swift',
    'app/Audio/AudioPolicy.swift',
}
APPROVED |= UPGRADE
PREFIXES = ('app/', 'core/', 'flow/', 'stageio/', 'SeatSwarm.xcodeproj/', 'tuning/', 'content/')
INSTALL = ROOT / 'docs/evidence/ost-v2-install'
DRIVE = 'app/Assets/Sound/Drive/'
MANIFEST = DRIVE + 'manifest.json'
MUSIC = {DRIVE + name + '.m4a' for name in ('opening', 'joy', 'lanternNight', 'quietRideHome')}
MUSIC |= {f'{DRIVE}{part}-{venue}.m4a' for part in ('base', 'color', 'sting')
          for venue in ('bus', 'cafe', 'theater', 'wedding', 'ferry', 'concert')}


def approval():
    path = INSTALL / 'approval.json'
    if digest(path) != 'b3ccbeb72a65ba0b5eac6fe4b1669ee13874ec06a74cf0731aa3b29dc324b0f3':
        raise ValueError('Untrusted D93 installation record')
    record = json.loads(path.read_bytes())
    if (record['parent'] != 'b2d4f18d8e9f9d3fe485121400b85bf8bc5e7dea'
            or set(record['reviewed_sha256']) != MUSIC | {MANIFEST}):
        raise ValueError('Expected exactly 22 music edits and the Drive manifest')
    return record


def digest(path):
    if not path.is_file() or path.is_symlink():
        raise ValueError('Missing or linked input ' + str(path))
    return hashlib.sha256(path.read_bytes()).hexdigest()


def baseline():
    index = PROOF/'build9.sha256'
    if digest(index) != PIN:
        raise ValueError('Untrusted Build 9 baseline')
    return {name: value for value, name in (line.split('  ', 1) for line in index.read_text().splitlines())}


def check(live=None):
    prior = baseline()
    checks = PROOF/'7049424/checks.json'
    if digest(checks) != '15f954967b6b83e464aeb47e737b812a90b95e34c5ca7bb35e9b56fb2af58fe6':
        raise ValueError('D83 missing Phase 1 gate receipt')
    if live is None:
        names = set(OST)
        for prefix in PREFIXES:
            for path in (ROOT/prefix).rglob('*'):
                if path.is_file() and not set(path.parts).intersection(
                        {'__pycache__','.DS_Store','xcuserdata','project.xcworkspace'}) and path.suffix != '.xcuserstate':
                    names.add(path.relative_to(ROOT).as_posix())
        live = {n: digest(ROOT / n) for n in names}
    def watched(n):
        return n.startswith(PREFIXES) or n in OST
    missing = {n for n in prior if watched(n)} - live.keys()
    delta = {n:v for n,v in live.items() if watched(n) and prior.get(n)!=v}
    music = approval()['reviewed_sha256']
    if missing or not delta.keys() <= APPROVED | music.keys():
        raise ValueError('D35 production freeze '+str(missing | (delta.keys()-APPROVED-music.keys())))
    for name, value in music.items():
        if delta.pop(name, None) != value or name not in prior:
            raise ValueError('D93 unapproved sound change ' + name)
    # Project only the four D96 build numbers back to Build 10 for the old receipt.
    project = 'SeatSwarm.xcodeproj/project.pbxproj'
    data = (ROOT/project).read_bytes()
    current = b'CURRENT_PROJECT_VERSION = "11";'
    if data.count(current) != 4 or delta.get(project) != hashlib.sha256(data).hexdigest():
        raise ValueError('D96 expected four Build 11 configurations')
    delta[project] = hashlib.sha256(data.replace(current, b'CURRENT_PROJECT_VERSION = "10";')).hexdigest()
    if digest(PROOF/'approved.json') != '9c64520e2712b1deb1264ad2312b3f4c2b37009d61f0a5212e7618d6b4f13aa5':
        raise ValueError('Build 10 review changed')
    review = json.loads((PROOF/'approved.json').read_bytes())
    if review != dict(parent=PARENT,reviewed_sha256=delta):
        raise ValueError('Unreviewed Build 10 source change')
    for n in delta:
        old = PROOF/'frozen'/n
        if n not in prior:
            if n not in UPGRADE or not n.endswith('.swift'):
                raise ValueError('Unexpected production addition '+n)
            continue
        if digest(old) != prior[n]:
            raise ValueError('Wrong original '+n)
        if n in OST:
            lines=(ROOT/n).read_text().splitlines(keepends=True)
            start=lines.index('concurrency:\n')
            if ''.join(lines[:start]+lines[start+3:])!=old.read_text():
                raise ValueError('D80 must be the only OST workflow edit')
        if n.endswith('.pbxproj'):
            # The generator adds only reviewed sources to the app target.
            subprocess.run([sys.executable,'-B','tools/make_project.py','--check'],cwd=ROOT,check=True)
            settings = lambda text: [line.strip() for line in text.splitlines() if 'buildSettings =' in line]
            expected = old.read_text().replace('CURRENT_PROJECT_VERSION = "9";','CURRENT_PROJECT_VERSION = "11";')
            if not settings(expected) or settings(expected) != settings((ROOT/n).read_text()):
                raise ValueError('D82 project configuration drift')
        if n=='tuning/default.json':
            expected=json.loads(old.read_bytes())
            expected.update(rushOpeningSeconds=18,rushFloorSeconds=6,rippleGraceTicks=120)
            expected.update(liftFrames=3,liftPressMilli=34,swapRise=72,displacedDip=20,landFrames=12,landPressMilli=26)
            expected.update(hapticLift=55,hapticHover=24,hapticLand=67,
                            hapticRipple=78,hapticFrown=32,hapticStamp=86)
            if json.loads((ROOT/n).read_bytes()) != expected:
                raise ValueError('D84/D85/D89 tuning drift')
            subprocess.run([sys.executable,'-B','tools/bake.py','--check'],cwd=ROOT,check=True)
    from unlock_scope import historical_changes
    return {**{n:prior.get(n) for n in delta.keys() | music.keys()}, **historical_changes(prior)}
