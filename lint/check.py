#!/usr/bin/env python3
"""Dependency-free source boundaries. The private function check is intentionally file-scoped."""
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
LABELS = r'\b(?:SKLabelNode|UILabel|Text|TextField|TextEditor|Label|UITextView|UITextField|CATextLayer|UIProgressView|ProgressView|Gauge|UISlider)\b'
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
    if path.startswith('core/'):
        rules.update(CORE_RULES)
        for hit in re.finditer(r'(?i)swiftlint\s*:\s*disable|swift-format-ignore', source):
            yield flag('suppression', hit)
    if path.startswith('swarm/'):
        rules['headless'] = r'\bimport\s+(?:UIKit|SpriteKit|SwiftUI|AVFoundation|AppKit|SeatSwarm)\b'
    if path.startswith(GAME):
        rules['INV-19'] = LABELS
    if path.startswith(('app/', 'core/')) and path != 'core/Ride.swift':
        rules['tuning'] = FEEL
    code = COMMENTS.sub(lambda m: re.sub(r'[^\n]', ' ', m.group()), source)
    for name, pattern in rules.items():
        for hit in re.finditer(pattern, code):
            yield flag(name, hit)
    if path.startswith(('core/', 'swarm/')):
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
    ]
    for folder, source, expected in tests:
        found = {key for key, _, _ in inspect(folder.rstrip('/') + '/Probe.swift', source)}
        if found != ({expected} if expected else set()):
            sys.exit(f'Boundary control failed for {source!r}. Expected {expected}, got {found}.')
    print(f'G2 passed {len(tests)} boundary controls.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--self-test', action='store_true', help='Run only the injected control cases')
    options = parser.parse_args()
    negative_controls()
    if options.self_test:
        sys.exit(0)
    failures = 0
    files = [p for folder in ('app', 'core', 'swarm') for p in sorted((ROOT / folder).rglob('*.swift'))]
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
