#!/usr/bin/env python3
"""CL-1 through CL-7. Runs in a Git checkout or the unpacked release."""
from hashlib import sha256
import build10_scope
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / 'docs/evidence/build8'
INDEX = '55ab90948b9adda8091290ce465b42643098f3360423bdb57cdead202876c956'
PRODUCTION = ('core', 'flow', 'stageio', 'app', 'swarm', 'tools')
PINNED = ('content/', 'tuning/', 'app/Assets/', 'app/Assets.xcassets/', 'assets/ost-v2/',
          'tools/ost/', 'tools/audio/', 'docs/ost/', 'docs/evidence/ost-v2/',
          'docs/evidence/ost-v2-integration/', 'config/')
PINNED_FILES = {'.github/workflows/ost.yml', '.github/workflows/ost-integration.yml',
                'tests/regressions/test_ost.py', 'docs/Verification-OST-v2.md',
                'docs/Verification-OST-v2-integration.md', 'app/PassStore.swift'}
SKIP = {'.DS_Store', '__pycache__', 'xcuserdata', 'project.xcworkspace'}
COMMENT = re.compile(r'//[^\n]*|/\*.*?\*/', re.S)
QUOTED = re.compile(r'"(?:[^"\\]|\\.)*"')
ENUM = r'(?:Preference|Reach|NeighbourKind)'
BAR = re.compile(rb'"bar"\s*:\s*\{[^{}]*"gold"\s*:\s*\{\s*"ticks"\s*:\s*([0-9]+)\s*\}'
                 rb'\s*,\s*"silver"\s*:\s*\{\s*"ticks"\s*:\s*([0-9]+)\s*\}\s*\}')
SWIFT = {p.relative_to(ROOT).as_posix(): COMMENT.sub('', p.read_text(encoding='utf8'))
         for folder in PRODUCTION for p in sorted((ROOT / folder).rglob('*.swift'))}
CODE = {name: QUOTED.sub('""', text) for name, text in SWIFT.items()}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def file_digest(path):
    require(path.is_file() and not path.is_symlink(), f'missing or linked {path}')
    return sha256(path.read_bytes()).hexdigest()


def block(source, opening, top_only=False):
    depth = 1
    result = []
    for c in source[opening + 1:]:
        depth += (c == '{') - (c == '}')
        if not depth:
            return ''.join(result)
        if depth == 1 or not top_only:
            result.append(c)
    raise ValueError('unbalanced Swift block')


def no_raw_links(source):
    # StageError.links is a decode failure, never a graph read.
    return not re.search(r'\.\s*(?:links|contacts|audible|chatter|neighbors)\b',
                         re.sub(r'\bStageError\.links\b', '', source))


def adjacency():
    for name, code in CODE.items():
        if name not in ('core/Stage.swift', 'core/Adjacency.swift'):
            require(no_raw_links(code), 'direct link read in ' + name)
    for name in ('core/Evaluate.swift', 'app/Render/Gameplay/NeighbourRing.swift',
                 'app/Input/SeatAccess.swift', 'flow/RuleReadout.swift'):
        require('Adjacency.' in CODE[name], 'missing typed reach dependency in ' + name)
    require('Adjacency.earshot' in CODE['core/Evaluate.swift'], 'quiet must use earshot')


def numerals():
    for name, text in SWIFT.items():
        if not name.startswith('app/') and name != 'flow/Peek.swift':
            continue
        code = CODE[name].replace('node is SKLabelNode', '')
        require(not re.search(r'\bSKLabelNode\b', code), 'SpriteKit text in ' + name)
        if name.startswith('app/Render/Gameplay/'):
            require(not re.search(r'\b(?:UILabel|CATextLayer|UITextView|TextField)\b', code),
                    'live text in ' + name)
        if name in ('app/Render/Story/RideNote.swift', 'flow/Peek.swift'):
            require(not re.search(r'\.text\s*=\s*"[^"]*\d', text), 'live numeral in ' + name)
    ticket = SWIFT['app/Render/Story/CompletionTicket.swift']
    require('ride.count' in ticket and 'receipt.punched(' in ticket and 'receipt.dotted(' in ticket,
            'missing ticket count, punches or dotted par')
    require(not re.search(r'\.text\s*=\s*[^\n]*(?:\.moves\b|\.spoken\b|\.completion\b|Moves \\[(])', ticket),
            'moves must use punches during play')
    require('MoveReceipt(game.bus).completion' in CODE['app/RideController.swift'],
            'missing result summary')
    require('ride.count' in SWIFT['app/Debug/Tour.swift'] and 'noHUD(' in CODE['app/Debug/Tour.swift'],
            'missing native visible-digit audit')


def exhaustive(source):
    typed = set(re.findall(r'\b(\w+)\s*:\s*' + ENUM + r'\b', source))
    typed.update(('reach', 'preference', 'neighbourKind'))
    scopes = []
    for match in re.finditer(r'\b(?:enum|extension)\s+' + ENUM + r'\b[^{]*\{', source):
        start = match.end() - 1
        scopes.append((start, start + len(block(source, start)) + 1))
    for match in re.finditer(r'\bswitch\s+([^{}]+)\{', source):
        expr = match[1].strip()
        direct = block(source, match.end() - 1, top_only=True)
        target = (expr.split('.')[-1] in typed or
                  (expr == 'self' and any(a < match.start() < b for a, b in scopes)) or
                  re.search(r'\bcase\s+\.(?:rowBehind|rowAhead|earshot|neighbour|clearSightline)\b', direct))
        if target and re.search(r'\bdefault\s*:', direct):
            return False
    return True


def switches():
    for name, code in CODE.items():
        require(exhaustive(code), 'default in typed reach or preference switch in ' + name)
    body = CODE['core/Adjacency.swift']
    for kind in ('bench', 'facing', 'rowAhead', 'rowBehind'):
        require(body.count('.neighbour(.' + kind + ')') >= 2, 'missing phrase or speech for ' + kind)
    require('.earshot' in body and 'dashed' in body, 'missing earshot style')


def guidance():
    for name, code in CODE.items():
        if name.startswith('app/') and not name.startswith('app/Debug/'):
            require(not re.search(r'\bSolver\b', code), 'solver in UI ' + name)
            if 'FeedbackFixture' in code:
                # The old simulator variant study may set up a solved room
                # before it records a result, never during interactive use.
                start = code.index('FeedbackFixture')
                prefix = code[:start]
                require(code.count('FeedbackFixture') == 1 and
                        'func qaFeedbackVariant()' in prefix and
                        'guard isolated, cabin.ready' in prefix and
                        prefix.rfind('#if DEBUG || targetEnvironment(simulator)') > prefix.rfind('#endif'),
                        'solver setup outside isolated simulator study')


def words(text):
    return len(re.findall(r"\b[\w’'-]+\b", text))


def parent_index():
    index = BASE / 'build7.sha256'
    require(file_digest(index) == INDEX, 'Build 7 checksum index changed')
    return {row.split('  ', 1)[1]: row.split('  ', 1)[0]
            for row in index.read_text(encoding='utf8').splitlines()}


def copy_limits():
    pinned = parent_index()
    for name, text in SWIFT.items():
        if not name.startswith(('flow/', 'app/', 'core/', 'stageio/')):
            continue
        previous = set()
        if name in pinned:
            old = ROOT / name
            if file_digest(old) != pinned[name]:
                old = BASE / 'frozen' / name
                if not old.exists():
                    old = ROOT / 'docs/evidence/release/frozen' / name
                if not old.exists():
                    old = build10_scope.PROOF / 'frozen' / name
                if not old.exists():
                    old = ROOT/'docs/evidence/build17/frozen'/name
                require(file_digest(old) == pinned[name], 'missing original ' + name)
            previous = set(QUOTED.findall(COMMENT.sub('', old.read_text(encoding='utf8'))))
        for value in QUOTED.findall(text):
            if value not in previous and not name.startswith('app/Debug/'):
                require(words(value) <= 12, f'long new text in {name} {value}')
            require(not re.search(r'\bneighbors?(?:hood|ing)?\b', value, re.I), 'use neighbour in ' + name)
    # Reserve a word for the cast name and one for dynamically composed phrases.
    # INV-148 and INV-152 also count the assembled rows on the actual cast.
    row = SWIFT['flow/Peek.swift']
    for line in row.splitlines():
        for value in QUOTED.findall(line):
            require(words(value) + 1 + int(' + ' in line) <= 8, 'long peek row ' + value)
            require(not re.search(r'\d', value), 'live numeral in a peek row')
    note = SWIFT['app/Render/Story/RideNote.swift']
    require('Make everyone happy' in note, 'missing cast header')
    for name in ('core/Adjacency.swift', 'flow/MoveReceipt.swift', 'app/Render/Story/CompletionTicket.swift',
                 'app/Render/Story/RideNote.swift'):
        for value in QUOTED.findall(SWIFT[name]):
            require(words(value) <= 12, f'long text in {name} {value}')
    for path in (ROOT / 'content/stages').glob('*/*.json'):
        require(len(json.loads(path.read_bytes())['storyBeat'].split()) <= 8, 'long story beat ' + str(path))


def masked(data):
    # Only the actual digit spans for gold and silver may change. Even whitespace
    # elsewhere in the original file, and bronze, par and source, remain pinned.
    row = json.loads(data)
    if 'gate' in row['lanterns']['bar']:
        gate = row['lanterns']['bar'].pop('gate')
        require(row['id'] == 9 and gate == {'event': {'tick': 1200}}, 'unexpected event gate')
        data = (json.dumps(row, indent=2, ensure_ascii=False)+'\n').encode()
    matches = list(BAR.finditer(data))
    require(len(matches) == 1, 'expected one lantern bar')
    item = matches[0]
    row = json.loads(data)
    bar = row['lanterns']['bar']
    ticks = tuple(int(item[k]) for k in (1, 2))
    require(ticks == (bar['gold']['ticks'], bar['silver']['ticks']), 'wrong lantern field')
    require(0 < ticks[0] < ticks[1] <= row['duration'], 'invalid lantern ticks')
    return data[:item.start(1)] + data[item.end(1):item.start(2)] + data[item.end(2):]


def freeze():
    parent = {n: digest for n, digest in parent_index().items()
              if n.startswith(PINNED) or n in PINNED_FILES}
    audio = SWIFT['app/Audio/BusAudio.swift']
    require(re.search(r'if\s+name\s*==\s*"hmm"\s*\{\s*effect.volume\s*=\s*0\.12\s*\}', audio),
            'frown player gain missing')
    live = set(PINNED_FILES)
    for folder in PINNED:
        for path in (ROOT / folder).rglob('*'):
            if not SKIP.intersection(path.parts) and path.is_file():
                live.add(path.relative_to(ROOT).as_posix())
    require(live == set(parent), 'unexpected or missing files ' + str(sorted(live ^ set(parent))))
    changed = 0
    phase_one = build10_scope.check()
    for name, expected in parent.items():
        if phase_one.get(name) == expected:
            continue
        path = ROOT / name
        if file_digest(path) == expected:
            continue
        require(name.startswith('content/stages/') and name.endswith('.json'), 'changed ' + name)
        before = BASE / 'frozen' / name
        require(file_digest(before) == expected, 'stale or missing reference ' + name)
        require(masked(before.read_bytes()) == masked(path.read_bytes()), 'non-bar edit in ' + name)
        changed += 1
    require(sum(n.startswith('content/stages/') for n in parent) == 48, 'missing stage')
    print(f'CL-6 compared {len(parent)} protected files. {changed} stages changed only approved lantern fields.')


def ethics():
    banned = re.compile(
        r'moves?[ _-]*(?:left|remaining|budget|limit)|(?:remaining|limited|buy)[ _-]*moves?'
        r'|countdown|streak|UNUserNotificationCenter|UNNotificationRequest|registerForRemoteNotifications'
        r'|requestAuthorization|\b(?:dispatchSourceTimer|NSTimer|scheduledTimer|Timer)\b'
        r'|\b(?:limited time|offer ends|time left|refill lives)\b', re.I)
    for name, text in SWIFT.items():
        if not name.startswith(('core/', 'flow/', 'app/', 'stageio/')):
            continue
        # Existing skippable crossing animation, with no purchase or player limit.
        if name == 'app/Render/Story/RideCards.swift':
            text = text.replace('private var timer: Timer?', '', 1)
            text = text.replace('timer?.invalidate()', '', 2)
            text = text.replace('timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true)', '', 1)
        match = banned.search(text)
        require(not match, 'prohibited mechanic in ' + name + (': ' + match[0] if match else ''))


def speech():
    peek = SWIFT['flow/Peek.swift']
    phrase = SWIFT['flow/RuleReadout.swift']
    require('Wants quiet (no chatter within two seats)' in phrase and 'dashed' not in phrase,
            'INV-169 quiet copy')
    require(peek.count('Neighbours:') == 1 and re.search(
        r'if mark == \.quiet\s*\{\s*spoken = label \+ "\. Neighbours: "', peek), 'INV-169 extra reach')
    require('Dots = par' in SWIFT['app/Render/Story/CompletionTicket.swift'], 'missing par label')
    require('Gold for all happy when the street opens' in SWIFT['flow/MoveReceipt.swift'], 'event copy')


def main():
    errors = []
    speech()
    checks = [adjacency, numerals, switches, guidance, copy_limits, freeze, ethics]
    for number, check in enumerate(checks, 1):
        try:
            check()
            print(f'CL-{number} PASS {check.__name__}')
        except (OSError, ValueError, KeyError) as error:
            errors.append(f'CL-{number} FAIL {error}')
    if errors:
        sys.exit('\n'.join(errors))


if __name__ == '__main__':
    main()
