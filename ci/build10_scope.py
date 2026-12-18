"""Project the reviewed Phase 1 code and CI edits onto the pinned Build 9 tree."""
import hashlib
import json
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
PREFIXES = ('app/', 'core/', 'flow/', 'stageio/', 'SeatSwarm.xcodeproj/', 'tuning/', 'content/')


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
    if missing or not delta.keys() <= APPROVED:
        raise ValueError('D35 production freeze '+str(missing | (delta.keys()-APPROVED)))
    review = json.loads((PROOF/'approved.json').read_bytes())
    if review != dict(parent=PARENT,reviewed_sha256=delta):
        raise ValueError('Unreviewed Build 10 source change')
    for n in delta:
        old = PROOF/'frozen'/n
        if digest(old) != prior[n]:
            raise ValueError('Wrong original '+n)
        if n in OST:
            lines=(ROOT/n).read_text().splitlines(keepends=True)
            start=lines.index('concurrency:\n')
            if ''.join(lines[:start]+lines[start+3:])!=old.read_text():
                raise ValueError('D80 must be the only OST workflow edit')
        if n.endswith('.pbxproj'):
            target=old.read_text().replace('CURRENT_PROJECT_VERSION = "9";','CURRENT_PROJECT_VERSION = "10";')
            if (ROOT/n).read_text()!=target:
                raise ValueError('D82 must be the only project change')
    return {n:prior[n] for n in delta}
