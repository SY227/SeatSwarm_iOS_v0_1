"""Project reviewed D77–D103 source and CI edits onto the pinned Build 9 tree."""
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


# Only the five D97–99 production files below may differ from 295a69e.
FIXES = {
    'app/Audio/BusAudio.swift': '7dc212b2a1eeb53889caa9f7ddf60e4ab7d3e7ea3723bee48796d0251d7af6e1',
    'app/Debug/ClarityTiming.swift': 'c2c178ca5b57c0713d87f86f2eaf738503250555321b322daec781da36ea2d42',
    'app/PassStore.swift': '6fe2dd0ca55070bec83f3be772c9332b3588e62006bb55c92058e45aa0249c3c',
    'app/Render/Gameplay/Prewarm.swift': '5c630a241e2611de8bf2b2dacab8d9f39b4ad580e2b4ff63ce6b271c896ba1d7',
    'app/Render/Gameplay/RideScene.swift': '2979286738f1c46899206aa9cd0792331a69fdba3375eb29d45945f97e51545f',
}


# Only these four files can change above the pinned Build 12 app sources.
FIXES14 = {
    'app/Debug/Tour.swift': '66dfeb4ba970341466e36fba92dc5742de78e0d5ddc7df74c27fa0b729fca1b2',
    'app/Render/Gameplay/RideScene.swift': 'd41fdd07af2ec30e45f15e68ba01c0cafcfca944e9cf682a50ba868c51e70340',
    'app/Render/Story/Postcard.swift': '04883aeafe8f2f0be2e739411e944228f35b3404178afed3f2fd8a65bf11601c',
    'app/RideController.swift': 'f53c9232fa9a09acd2c6bb283555e6db253cec53a6136a267053bb3cbfcfa166',
}


# Review the Concert and checkout changes independently of D100–103.
FOLLOW_UP = {
    'app/Render/Story/CompletionTicket.swift': '0d3dce907d158d2dfeb3a226bfb7a32cc097f31674b9515c5718f4be6c239783',
    'app/Render/Story/RideNote.swift': '14d9120fca52dcb845e0bdd8ec75f53e9b6307613b244b7312335dab5d6624cf',
    'app/PassStore.swift': '3f9ad89bf68e7238707aacf87c0d0a8b9ad766368574c60ed076e146b52c8fb9',
}


# Pin the end-of-ride changes separately from the Build 15 checkout fix.
END_FRAME = {
    'app/Render/Story/RideNote.swift': 'c3327ab7ebc3fab349cd21d177e10b698b83be39a386aa7ddb36039def5d0a10',
    'app/Render/Gameplay/Cabin.swift': '553de5f1ba8d71b882015c4fff7d170929d1dfc6f33e12a3b109d552ce917897',
}


def build15():
    path = ROOT/'docs/evidence/build16/build15.sha256'
    if digest(path) != 'f00548f5c18c2118a9f833861bade079bbc274a5123c84e1ec12167571990294':
        raise ValueError('Untrusted a375aff manifest')
    return {n:v for v,n in (line.split('  ',1) for line in path.read_text().splitlines())}


def build14():
    path = ROOT/'docs/evidence/build14/follow-up/build14.sha256'
    if digest(path) != '9109a52756150c2ffd0d9e3f6a62c3f0a65c95eeeabf346e6f44c4fe6d623911':
        raise ValueError('Untrusted c54d384 manifest')
    return {n:v for v,n in (line.split('  ',1) for line in path.read_text().splitlines())}


def build12():
    path = ROOT/'docs/evidence/build14/build12.sha256'
    if digest(path) != 'a1be64e584aea09ed2d786cd5961bf2a6fcfd2e0a5c89e971034789006c0f271':
        raise ValueError('Untrusted bc90cbd manifest')
    return {n:v for v,n in (line.split('  ',1) for line in path.read_text().splitlines())}


def build11():
    path = ROOT/'docs/evidence/build12/build11.sha256'
    if digest(path) != '954da6e71c6e910f3ed963df29abade1d7f5d409fc5569e302abd77b89ad1ecf':
        raise ValueError('Untrusted 295a69e manifest')
    return {n:v for v,n in (line.split('  ',1) for line in path.read_text().splitlines())}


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
    # Check each new digest before reconstructing the exact old review.
    previous = build15()
    for name, approved in END_FRAME.items():
        if delta.get(name) != approved or previous[name] == approved:
            raise ValueError('Unreviewed Build 16 source change ' + name)
        delta[name] = previous[name]
    shipped = build14()
    for name, approved in FOLLOW_UP.items():
        if delta.get(name) != approved or shipped[name] == approved:
            raise ValueError('Unreviewed follow-up source change ' + name)
        delta[name] = shipped[name]
    base = build12()
    for name, approved in FIXES14.items():
        if delta.get(name) != approved or base[name] == approved:
            raise ValueError('Unreviewed Build 14 source change ' + name)
        delta[name] = base[name]
    parent = build11()
    for name, approved in FIXES.items():
        if delta.get(name) != approved or parent[name] == approved:
            raise ValueError('Unreviewed Build 12 source change ' + name)
        delta[name] = parent[name]
    # Project only the four Build 16 numbers back to Build 10 for the old receipt.
    project = 'SeatSwarm.xcodeproj/project.pbxproj'
    data = (ROOT/project).read_bytes()
    current = b'CURRENT_PROJECT_VERSION = "16";'
    if data.count(current) != 4 or delta.get(project) != hashlib.sha256(data).hexdigest():
        raise ValueError('Expected four Build 16 configurations')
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
            expected = old.read_text().replace('CURRENT_PROJECT_VERSION = "9";','CURRENT_PROJECT_VERSION = "16";')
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
