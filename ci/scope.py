"""Freeze D21 and let the compiler enforce future case coverage."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
stages = ROOT / 'content/stages'
assert {p.name for p in stages.iterdir() if p.is_dir()} == set(
    'bus cafe theater wedding ferry concert'.split()), 'D21 requires the original six venues'
assert len(list(stages.glob('*/*.json'))) == 48
evaluate = (ROOT / 'core/Evaluate.swift').read_text()
rules = evaluate.split('enum Preference:', 1)[1].split('public var family:', 1)[0]
assert set(re.findall(r'\b[a-z][A-Za-z]*\b', rules)) == set((
    'case near avoid alone freshAir bakery quiet company window sightline openView scenery '
    'clearSightline likesNoise sheltered faceTravel nearGroup').split()), 'D21 freezes preference cases'


def block(text, start):
    tail = text.split(start, 1)[1].split('{', 1)[1]
    depth = 1
    for i, character in enumerate(tail):
        depth += (character == '{') - (character == '}')
        if not depth:
            return tail[:i]
    raise AssertionError(f'Unbalanced block for {start}')


for path in (ROOT / 'core/Evaluate.swift', ROOT / 'flow/RuleReadout.swift', ROOT / 'app/Input/SeatAccess.swift'):
    text = path.read_text()
    for switch in re.finditer(r'switch (?:rule\.)?preference\s*\{', text):
        assert not re.search(r'\bdefault\s*:', block(text[switch.start():], 'switch')), path
    for scope in ('extension Disruption', 'enum Preference:'):
        if scope in text:
            assert not re.search(r'\bdefault\s*:', block(text, scope)), (path, scope)
print('D21 verified the 48 stops, six venues, preference set and exhaustive forecast switches.')
