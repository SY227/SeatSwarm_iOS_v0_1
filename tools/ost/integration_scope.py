"""D38/D45/D48. Verify the immutable scope of OST integration against db0c63a.

The production digest uses the existing inventory format from tools/ost/lint.py.
This module works without Git, a PDF renderer or a network connection. The
integration manifest selector separately checks every installed music choice.
"""
import argparse
from hashlib import sha256
import json
import math
from pathlib import Path
import plistlib
import re
import struct
import wave

ROOT = Path(__file__).resolve().parents[2]
GAME = 'a2ec397b9ac73d16d0341536159dc746b6db0b20be85f8381332a0473e820bc0'
SOUND_LIST = '0651e626bd59dc0474ae6194f4ffd8733be1e72aab4b747ca6bdcb5209c9236b'
MUSIC_LIST = 'cc0f66169fcd478736de8d98564b46223828d1460f8c19ed4d631394698ea0ec'
DRIVE_LIST = 'b469b11b14dc473602df6f9f0ea9c89bd8122e239638a1b6f6d6ca064a829ea3'


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def digest(path):
    require(path.is_file() and not path.is_symlink(), f'Missing or linked file {path}')
    return sha256(path.read_bytes()).hexdigest()


def reference(relative, pin):
    path = ROOT / relative
    require(digest(path) == pin, f'INV-122 Build 6 reference changed: {relative}')
    return json.loads(path.read_bytes())


def members(folder):
    # Ignore local IDE state, following the book's production inventory.
    for path in folder.rglob('*'):
        parts = path.relative_to(folder).parts
        if {'.DS_Store', 'xcuserdata', 'project.xcworkspace', '__pycache__'}.intersection(parts):
            continue
        require(not path.is_symlink(), f'Unexpected link {path}')
        if path.is_file() and path.suffix != '.xcuserstate':
            yield path


def audio_scope(baseline):
    sound = ROOT / 'app/Assets/Sound'
    drive = sound / 'Drive/manifest.json'
    original = reference('docs/ost/manifest.json', SOUND_LIST)['installed']
    catalog = reference('docs/evidence/ost-v2/music-before.json', MUSIC_LIST)
    music = {r['file']: r['sha256'] for r in catalog.values()}
    require(len(music) == 22 and all(original.get(k) == v for k, v in music.items()),
            'INV-122 inconsistent Build 6 music references')
    live = {file.relative_to(sound).as_posix(): digest(file)
            for file in members(sound) if file != drive}
    require(live.keys() == original.keys(), 'INV-122 sound inventory changed')
    for name in original.keys() - music.keys():
        require(live[name] == original[name], f'INV-122 changed non-music file {name}')
    drive_hash = digest(drive)
    expected = {name.removeprefix('Drive/'): h for name, h in live.items() if name.startswith('Drive/')}
    require(json.loads(drive.read_bytes()) == expected, 'OL-13 Drive manifest differs from disk')
    if baseline or live == original:
        require(live == original and drive_hash == DRIVE_LIST, 'INV-122 original Drive mismatch')
    if not baseline:
        store = ROOT / 'assets/ost-v2/v1'
        require(not store.is_symlink() and {p.name for p in store.glob('*.m4a')} == {
            Path(name).name for name in music}, 'INV-122 expected the 22 Build 6 fallback files')
        for name, expected_hash in music.items():
            require(digest(store / Path(name).name) == expected_hash,
                    f'INV-122 changed v1 fallback {name}')
    source = 'installed baseline' if baseline else 'fallback store'
    print(f'INV-122 PASS · 22/22 {source}, 49/49 non-music. Drive SHA-256 {drive_hash}')


def rms(path):
    # Integer PCM scale matches ffmpeg astats on the two pinned mono files.
    with wave.open(str(path), 'rb') as wav:
        require(wav.getnchannels() == 1 and wav.getsampwidth() == 2, 'INV-130 expected mono PCM16')
        frames = wav.getnframes()
        energy = sum(x * x for x, in struct.iter_unpack('<h', wav.readframes(frames)))
        return 10 * math.log10(energy / frames / 32767**2)


def mix_scope():
    params = json.loads((ROOT / 'tuning/default.json').read_bytes())
    ride = (ROOT / 'core/Ride.swift').read_text(encoding='utf-8')
    for key, value in [('duckDb', -6), ('maxCues', 2)]:
        require(params[key] == value and f'public static let {key} = {value}\n' in ride,
                f'INV-130 changed {key}')
    voices = (ROOT / 'flow/VoiceAllocator.swift').read_text(encoding='utf-8')
    player = (ROOT / 'app/Audio/BusAudio.swift').read_text(encoding='utf-8')
    require('static let attackMilliseconds = 46\n' in voices
            and 'TimeInterval(VoiceAllocator.attackMilliseconds) / 1000' in player
            and 'leadLevels: [Float] = [0.42, 0.61, 0.28]' in player,
            'INV-130 changed attack or lead levels')
    frown, chain = (rms(ROOT / 'app/Assets/Sound/Six' / name) for name in ('hmm.wav', 'chain3.wav'))
    require((round(frown, 3), round(chain, 3)) == (-15.727, -25.294), 'INV-130 reference RMS changed')
    print(f'INV-130 PASS · unchanged −6 dB, cap 2, 46 ms, frown {frown:.3f}, '
          f'chain3 {chain:.3f} dBFS RMS. Installed INV-110 remains open.')


def game_scope():
    public_name = plistlib.loads((ROOT / 'app/Info.plist').read_bytes())['CFBundleDisplayName']
    require(public_name == 'Seat Swarm', 'OL-14 game title changed')
    old = re.compile(r'Preference\s*Seat\s*Swarm', re.I)
    docs = ROOT / 'docs/ost/integration'
    copy = [ROOT / 'docs/Verification-OST-v2-integration.md', *docs.rglob('*')]
    for path in copy:
        if path.is_file() and path.suffix in {'.html', '.md', '.txt', '.csv', '.json'}:
            require(not old.search(path.read_text(encoding='utf-8')), f'OL-14 stale title in {path}')
    groups = ['content', 'tuning', 'flow', 'core', 'app', 'stageio', 'SeatSwarm.xcodeproj']
    paths = sorted(p for group in groups for p in members(ROOT / group)
                   if ROOT / 'app/Assets/Sound' not in p.parents)
    inventory = sha256()
    for path in paths:
        inventory.update(path.relative_to(ROOT).as_posix().encode('utf-8') + b'\0')
        inventory.update(bytes.fromhex(digest(path)))
    require(inventory.hexdigest() == GAME, 'OL-15 INV-132 game sources, UI or content changed')
    print(f'OL-14/15 INV-132 PASS · {public_name}, {len(paths)} production files unchanged. SHA-256 {GAME}')


def check(baseline=False):
    audio_scope(baseline)
    mix_scope()
    game_scope()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--baseline', action='store_true', help='Check unmodified db0c63a before staging')
    check(parser.parse_args().baseline)
