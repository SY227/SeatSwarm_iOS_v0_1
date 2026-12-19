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


# Audit the playtest delta before replaying every historic approval.
# Changes to inputs outside these exact files remain outside this review.
PLAYTEST = {
    'SeatSwarm.xcodeproj/project.pbxproj': 'efa9c92d335ac143e96898d5ccf4a7d664a14cf523baeeeb09d21dd75a3851e1',
    'app/Audio/BusAudio.swift': '890b06148efb89f6ebf8b23f91a5cda5e7bbf52ee1035b905b68efc4e9259071',
    'app/Debug/Tour.swift': '6afcc8cc5a9f78b932aec263f185f1b47da2a4e525fe6899f4ea1529627adb9f',
    'app/Input/SeatAccess.swift': 'a8c5f3c51364476c23f654789332fa2a2b3a47c506acc74aa3f61df996c12680',
    'app/JourneyReset.swift': '94ebe6610739292896e890d0a60e65f2412ef63ce6e5bf3075fe14f71aea2333',
    'app/Render/Gameplay/Cabin.swift': 'ea1dd0938279e47809ffe0e9725553063b9918f92e9accda8dd6bd692e6a2836',
    'app/Render/Gameplay/FirstRideGuide.swift': '1306c0be4eb859402d3dd817908dbdc76e01f021a09027bfc2cf5a2b98d64d53',
    'app/Render/Gameplay/Prewarm.swift': 'aac667d2e8e399d8e3f98fb52a38244c63691b29dc1f1672aa62ceb643f25031',
    'app/Render/Gameplay/RideScene.swift': 'df2b3971996396f59c0b7728c999f3b0d76d60188e5007d1205d399cb3625905',
    'app/Render/Gameplay/RiderFeel.swift': '38b21eded4e1ca5e032625128c566099c8f87dbf3557b54b8426c7444f9f75cc',
    'app/Render/Gameplay/RiderSigns.swift': '72cf877a83054fff6d894acb449893ab75a8487433426f4526586b23e3fb590a',
    'app/Render/Gameplay/VenueLayers.swift': '741fc1dbad7ebc07238c3690fab0d4424761dadec9a3bd622c0e3658a18cac83',
    'app/Render/Gameplay/ViewHighlights.swift': 'c942fdbd8e41f12e924264d13e3ec2211900fd518bb2844d2d96075cf245e37b',
    'app/Render/Story/ArrivalTicket.swift': '1e166e3e23bfc370973f9a50f626ee0f8ecec9a20c93111f6362cde91b914a22',
    'app/Render/Story/CompletionTicket.swift': '07f6683627bf5ce4407df812018289f69aeb13ee748802ca8cf82c38a152d904',
    'app/Render/Story/DailyJournal.swift': '63c2c233b2c057a008a956ce1bd238be05ece4716e5feb439e268eb7dc43a3fa',
    'app/Render/Story/RideCards.swift': '39d5b1c1c4ec0529431ba40d2892491293cb93c17c4b93845f090ac49138ef49',
    'app/Render/Story/RideNote.swift': 'cced7b6c5824cdbb497ed4b9894376095b00c158f3900a49702f2fdac976cc4f',
    'app/Render/Story/StoryControls.swift': '89a2e8755fef42046b2f52abad7207ea6b7460da0b78948283b6d5a011c69f4b',
    'app/Render/Story/StoryLedger.swift': '49f2fdafa9cc99f592d9cd4542972678255a89a5ec4572d036ff4b16c2695fa7',
    'app/RideController.swift': 'f70ce1732d5b98d57f5c78bcffa06262896080fdfead59e68056e76e301f7616',
    'app/RideSession.swift': 'c43e74c5dbeaa8271f62b2e086b174144284ed885b0b8131191c71eb9e8a0f34',
    'flow/ArrivalFeedback.swift': 'e4aa9cd3adc190ff0a3eb8817c4c300b7fbf40ebfe640f0949fd0ddeee022e72',
    'flow/GuidedRide.swift': 'b56aab790e65dcd8767a3839071e024ef3cc873f7835310a0d804c89a96a2ff0',
    'flow/Journey.swift': '068be0c234a594d8e1a15571d0ae7e90da0b661fe7044ab1bff670a8c93b1144',
    'flow/Peek.swift': '6e3746d4dd1b4ca9f6fa7d42b0ad51c07a6fcb692f74bcd7790ccd2b4955a6fd',
    'flow/ReadingChanges.swift': '61464e2d80b6718bbd47d420e0ba161da3033ce7bd42c5b31cbb757fdfcfae78',
    'flow/RuleReadout.swift': 'e3a0058d6e2428d5d2af74732a02554101ee04812460f62a27fa43c6d7722d61',
    'flow/ViewWindows.swift': 'fb03befd9050c1f38f1ee61dbea6001624d75252cf0cf8e18893bcdf94c0d971',
}


def build16():
    path = ROOT/'docs/evidence/build17/build16.sha256'
    if digest(path) != '6e3abb7b6fdb05f83ed16241d9865c5b6747ff1d77c0ac00dde954bc03aded6b':
        raise ValueError('Untrusted 543fb87 manifest')
    return {n:v for v,n in (line.split('  ',1) for line in path.read_text().splitlines())}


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
    live = dict(live)
    reference = build16()
    for name, approved in PLAYTEST.items():
        if live.get(name) != approved or reference.get(name) == approved:
            raise ValueError('Unreviewed Build 17 input ' + name)
        if name in reference:
            live[name] = reference[name]
        else:
            del live[name]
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
    data = (ROOT/'docs/evidence/build17/frozen'/project).read_bytes()
    if (ROOT/project).read_bytes().count(b'CURRENT_PROJECT_VERSION = "17";') != 4:
        raise ValueError('Expected four Build 17 configurations')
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
            expected = old.read_text().replace('CURRENT_PROJECT_VERSION = "9";','CURRENT_PROJECT_VERSION = "17";')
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
    return {**{n:prior.get(n) for n in delta.keys() | music.keys() | PLAYTEST.keys()}, **historical_changes(prior)}
