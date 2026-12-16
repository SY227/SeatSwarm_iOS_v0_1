#!/usr/bin/env python3
"""Offline source boundaries. The private function check is intentionally file-scoped."""
import argparse
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GAME = 'app/Render/Gameplay/'
CORE_RULES = {
    'stdlib-only': r'\bimport\s+(?!Swift\b)\w+',
    'clock': r'\b(?:Date|NSDate|Clock|ContinuousClock|SuspendingClock|DispatchTime|ProcessInfo|CACurrentMediaTime|CFAbsoluteTimeGetCurrent|clock_gettime)\b',
    'random': r'\b(?:SystemRandomNumberGenerator|UUID|arc4random(?:_uniform)?|random|rand|drand48|randomElement|shuffled|shuffle)\s*[(.]',
    'unstable-hash': r'\b(?:Hasher|hashValue)\b',
    'floating-point': r'\b(?:Float(?:16|32|64|80)?|CGFloat|Double|TimeInterval)\b|(?<![$.])\b[0-9]+\.[0-9]+\b',
}
LABELS = r'\b(?:SKLabelNode|UILabel|Text|TextField|TextEditor|Label|UITextView|UITextField|CATextLayer|UIProgressView|ProgressView|Gauge|UISlider|NSAttributedString|NSMutableAttributedString|CTLineDraw|CTFrameDraw)\b'
# Restrict geometry patterns to seat operations. There are five bot personas and ten-second
# metrics windows, and wire bytes may be 10. None of these describe the width of a row.
SEAT_LITERAL = (
    r'\bSeatID\s*\.\s*all\b'
    r'|\b(?:0|5)\s*\.\.<\s*10\b|\b0\s*\.\.\.\s*9\b'
    r'|\b(?:seats?|seatCount|cushions?|columns?|columnCount|rowWidth|seatsPerRow|layout|places|intents|recent|graph)'
    r'(?:\.count)?\s*(?::\s*(?:U?Int\d*)\s*)?(?:==|[<>]=?|=|:)\s*(?:5|10)\b'
    r'|\b(?:raw|seat|index|position|slot|seatIndex|seatID|seatId)\s*[/%*+-]\s*(?:5|10)\b'
    r'|\b(?:5|10)\s*\*\s*(?:min\s*\(|row\b|seat\b)'
    r'|\b(?:layout|seats|places|occupants)\s*\.\s*(?:prefix|suffix|dropFirst|dropLast)\(\s*(?:5|10)\s*\)'
    r'|\b(?:layout|seats|places|occupants)\s*\[\s*0\s*\.\.<\s*5\b'
    r'|\bSeatID\s*\(\s*[^)\n]*\bnext\(\s*(?:5|10)\s*\)'
    r'|\bSeatID\s*\([^\n]*?%\s*(?:5|10)\b'
    r'|\b(?:Array|\[\w+\??\])\s*\(\s*repeating:[^)\n]*?,\s*count:\s*10\b'
    r'|\b(?:seat|cushion|position|index)\s*(?:<|>=)\s*10\b'
    r'|\bInt\.min\s*,\s*-1\s*,\s*10\s*,\s*Int\.max'
)
STAGE_LITERAL = (
    r'\b(?:stage|level)(?:Id|ID|\.id|\.rawValue)?\s*(?:==|!=)\s*[1-9]\d*\b'
    r'|\b(?:StageDefinition|StageID)\s*\(\s*(?:id\s*:\s*)?[1-9]\d*\b'
    r'|\bswitch\s+(?:\w+\.)*(?:stage|level)(?:Id|ID|\.id|\.rawValue)?\s*\{[^{}]*?\bcase\s+[1-9]\d*\b'
    r'|\b(?:func|struct|class|enum)\s+(?:build|make|draw|install|load)?(?:Stage|stage)\d+\b'
)
PLAY_TEXT = (
    r'\b(?:storyText|storyBeat|narration|caption|dialogue|subtitle|dialogText)\b'
    r'|\b(?:story|prologue|epilogue|chapter|title|dialog)\s*(?::\s*String\s*)?=\s*"'
    r'|\.\s*(?:text|attributedText|title)\s*=(?!=)'
    r'|\b(?:drawText|drawString|renderText|showStory|showDialogue)\s*\('
)
STATE_WRITE = (
    r'\b(?:bus|state|snapshot|simulation)\s*\.\s*(?:advance|drain|handle|restore|finish|interrupt|evaluateRoom|transit)\s*\('
    r'|\b(?:bus|state|snapshot|simulation)\s*(?:\.\s*\w+\s*)+(?:[&+\-*/]?=)(?!=)'
    r'|\binout\s+(?:SeatCore\.)?State\b'
    r'|\b(?:bus|state|snapshot|simulation)\s*(?::\s*State\s*)?=\s*State\s*\('
)
FLOW_IMPORTS = r'\bimport\s+(?!(?:Swift|Foundation|SeatCore)\b)\w+'
FLOW_IO = (
    r'\b(?:FileManager|FileHandle|UserDefaults|URLSession|URLRequest|NotificationCenter|Bundle|'
    r'OperationQueue|NSUbiquitousKeyValueStore)\b'
    r'|\bData\s*\(\s*contentsOf\s*:|\.\s*write\s*\(\s*to\s*:'
)
# SwiftPM will catch a missing dependency at compilation, but an extra dependency
# could go unnoticed until a future developer uses its APIs from the flow target.
FLOW_TARGET = re.compile(
    r'\.target\s*\(\s*name\s*:\s*"SeatFlow"\s*,\s*dependencies\s*:\s*\[([^\]]*)\]',
    flags=re.DOTALL,
)


def flow_dependencies(manifest):
    matches = FLOW_TARGET.findall(COMMENTS.sub('', manifest))
    if len(matches) != 1:
        return False
    return re.fullmatch(
        r'\s*(?:"SeatCore"|\.target\s*\(\s*name\s*:\s*"SeatCore"\s*\))\s*,?\s*', matches[0]
    ) is not None


FEEL = (r'\b(?:bufferTicks|confirmTicks|cancelTicks|seatGraceTicks|animTicks|maxLatencyTicks|'
        r'telegraphTicks|perCharTicks|venueTicks|liftPoints|minTargetPoints|happyPercent|duckDb|maxCues)'
        r'\b(?:\s*:\s*\w+)?\s*(?:=|:)\s*[+-]?\d')
FUNC = re.compile(r'\b(?:file)?private\s+(?:(?:mutating|nonmutating|static|class|final|nonisolated)\s+)*func\s+(\w+)\b')
COMMENTS = re.compile(r'//[^\n]*|/\*.*?\*/', flags=re.DOTALL)


def inspect(path, source):
    """Return (rule, line, detail) diagnostics. Keep line offsets stable when ignoring comments."""
    def flag(rule, match):
        return rule, source.count('\n', 0, match.start()) + 1, match.group()
    rules = {}
    if path.startswith(('core/', 'flow/')):
        rules.update(CORE_RULES)
        if path.startswith('flow/'):
            # Codable wire conversion is pure. Persistence, scene selection and media stay in the app.
            del rules['stdlib-only']
            rules['flow-imports'] = FLOW_IMPORTS
            rules['flow-io'] = FLOW_IO
            rules['flow-writes-simulation'] = STATE_WRITE
        for hit in re.finditer(r'(?i)swiftlint\s*:\s*disable|swift-format-ignore', source):
            yield flag('suppression', hit)
    if path.startswith('swarm/'):
        rules['headless'] = r'\bimport\s+(?:UIKit|SpriteKit|SwiftUI|AVFoundation|AppKit|SeatSwarm)\b'
    if path.startswith('stageio/'):
        rules['stage-loader'] = r'\bimport\s+(?!(?:Swift|Foundation|SeatCore)\b)\w+'
    # Ride.swift is generated from the legacy venue JSON. tools/bake.py --check owns
    # the complete file, including the original row width for v1 replay compatibility.
    if path.startswith(('core/', 'stageio/', 'swarm/', 'tests/')) and path != 'core/Ride.swift':
        rules['seat-graph'] = SEAT_LITERAL
    if path.startswith(('core/', 'stageio/', 'app/', 'flow/')):
        rules['stage-data'] = STAGE_LITERAL
    if path.startswith(GAME):
        rules['INV-19'] = LABELS
        rules['INV-30'] = PLAY_TEXT
        rules['read-only-render'] = STATE_WRITE
    if path.startswith(('app/', 'core/')) and path != 'core/Ride.swift':
        rules['tuning'] = FEEL
    code = COMMENTS.sub(lambda m: re.sub(r'[^\n]', ' ', m.group()), source)
    for name, pattern in rules.items():
        for hit in re.finditer(pattern, code):
            yield flag(name, hit)
    if path.startswith(('core/', 'swarm/', 'flow/')):
        identifiers = Counter(re.findall(r'\b\w+\b', code))
        for hit in FUNC.finditer(code):
            if identifiers[hit.group(1)] == 1:
                yield flag('unreferenced-private-function', hit)


def negative_controls():
    tests = [
        ('core', 'import UIKit', 'stdlib-only'),
        ('core', '@preconcurrency import Foundation', 'stdlib-only'),
        ('core', 'let t = Date()', 'clock'),
        ('core', 'let a = Int.random(in: 1...3)', 'random'),
        ('core', 'let b = passengers.randomElement()', 'random'),
        ('core', 'let c = SystemRandomNumberGenerator()', 'random'),
        ('core', 'let d = 0.25', 'floating-point'),
        ('core', 'let e = seed.hashValue', 'unstable-hash'),
        ('core', 'private mutating func unused() {}', 'unreferenced-private-function'),
        ('core', '// swiftlint:disable all', 'suppression'),
        ('app', 'let cancelTicks: Int = 15', 'tuning'),
        ('swarm', 'import SpriteKit', 'headless'),
        (GAME, 'let score = SKLabelNode(text: "10")', 'INV-19'),
        (GAME, 'let counter = Text("5")', 'INV-19'),
        (GAME, 'let meter = UIProgressView()', 'INV-19'),
        ('core', 'import Swift\nlet x = Ride.confirmTicks\n// Date()', None),
        ('core', 'let path = pairs.sorted { $0.1 > $1.1 }', None),
        ('core', 'private func roll() {}\nfunc play() { roll() }', None),
        (GAME, 'sprite.accessibilityLabel = "Owl"', None),
        ('app/Debug', 'let info = UILabel()', None),
        ('stageio', 'import SpriteKit', 'stage-loader'),
        ('stageio', 'import Foundation\nimport SeatCore', None),
        ('flow', 'import Foundation\nimport SeatCore\nlet out = try JSONEncoder().encode(save)', None),
        ('flow', 'import SwiftUI', 'flow-imports'),
        ('flow', 'import StageIO', 'flow-imports'),
        ('flow', 'let defaults = UserDefaults.standard', 'flow-io'),
        ('flow', 'let bytes = try Data(contentsOf: file)', 'flow-io'),
        ('flow', 'let id = UUID()', 'random'),
        ('flow', 'let now = Date()', 'clock'),
        ('flow', 'let rate = Double(ticks)', 'floating-point'),
        ('flow', 'state.seating = before', 'flow-writes-simulation'),
        ('flow', 'if stage.id == 23 { unlockEverything() }', 'stage-data'),
        ('tests', 'let seats = (0..<10).map(SeatID.init)', 'seat-graph'),
        ('tests', 'let last = SeatID(5)', None),
        ('swarm', 'let target = SeatID(rng.next(10))', 'seat-graph'),
        ('swarm', 'let key = 10 * min(a,b) + max(a,b)', 'seat-graph'),
        ('swarm', 'let rounds = sessions.count / 5', None),
        ('core', 'let row = position.raw / 5', 'seat-graph'),
        ('core', 'let columns = 5', 'seat-graph'),
        ('core', 'let seatCount: Int = 10', 'seat-graph'),
        ('tests', 'let row = layout[0..<5]', 'seat-graph'),
        ('core', 'let seats = graph.ids', None),
        ('core', 'let recent = Array(repeating: -100, count: 10)', 'seat-graph'),
        ('core', 'if stage.id == 12 { openCurtains() }', 'stage-data'),
        ('core', 'if stage.id == 0 { useLegacyReplay() }', None),
        ('stageio', 'let bus = StageDefinition(id: 1, venue: .bus)', 'stage-data'),
        (GAME, 'switch bus.stage.id { case 17: break; default: break }', 'stage-data'),
        (GAME, 'showStory(stage.storyBeat)', 'INV-30'),
        (GAME, 'let text = NSAttributedString(string: "The end")', 'INV-19'),
        (GAME, 'bus.advance(pending)', 'read-only-render'),
        (GAME, 'state.metrics.committed += 1', 'read-only-render'),
        (GAME, 'private var state = State()', 'read-only-render'),
        (GAME, 'var bus: State { session.state }', None),
        (GAME, 'let sunlight = WindowLight(State())', None),
        (GAME, 'if snapshot.tick == 0 { draw() }', None),
        ('app/Menu', 'let title = SKLabelNode(text: "Journey")', None),
    ]
    for folder, source, expected in tests:
        found = {key for key, _, _ in inspect(folder.rstrip('/') + '/Probe.swift', source)}
        if found != ({expected} if expected else set()):
            sys.exit(f'Boundary control failed for {source!r}. Expected {expected}, got {found}.')
    targets = [
        ('.target(name: "SeatFlow", dependencies: ["SeatCore"], path: "flow")', True),
        ('.target(name: "SeatFlow", dependencies: ["SeatCore", "StageIO"])', False),
        ('// .target(name: "SeatFlow", dependencies: ["SeatCore"])', False),
    ]
    for manifest, valid in targets:
        if flow_dependencies(manifest) != valid:
            sys.exit(f'Boundary control failed for {manifest!r}.')
    print(f'G2 passed {len(tests) + len(targets)} boundary controls.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true', help='Run only the injected control cases')
    options = parser.parse_args()
    negative_controls()
    if options.self_test:
        sys.exit(0)
    if not flow_dependencies((ROOT / 'Package.swift').read_text(encoding='utf-8')):
        sys.exit('SeatFlow must declare only the SeatCore target as its dependency.')
    failures = 0
    files = [p for folder in ('app', 'core', 'stageio', 'flow', 'swarm', 'tests')
             for p in sorted((ROOT / folder).rglob('*.swift'))]
    for item in (ROOT / 'content').rglob('*.swift'):
        print(f'{item.relative_to(ROOT)}: stage definitions belong in JSON.', file=sys.stderr)
        failures += 1
    for src in files:
        relative = src.relative_to(ROOT).as_posix()
        for rule, line, detail in inspect(relative, src.read_text(encoding='utf-8')):
            print(f'{relative}:{line}: error: {rule} [{detail}]', file=sys.stderr)
            failures += 1
    if not any(p.is_relative_to(ROOT / GAME) for p in files):
        sys.exit('INV-19 requires gameplay renderer sources under app/Render/Gameplay/.')
    if failures:
        sys.exit(f'G2 found {failures} source boundary violation(s).')
    print(f'G2 inspected {len(files)} files.')
