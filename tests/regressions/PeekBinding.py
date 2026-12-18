"""Guard the repeated landmark change that triggered a 33.761 ms app frame.

This source regression checks binding and accessibility. Native timing and
the 16 real viewports still have to pass independently.
"""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[2]
note = (root / 'app/Render/Story/RideNote.swift').read_text()
room = json.loads((root / 'content/stages/concert/48.json').read_text())
cat = room['initial'].index(0)
assert room['graph']['seats'][cat]['side'] == 'right'
assert 'openView!' in room['today'][0]
assert [(x['at'], x['side']) for x in room['timeline'][:2]] == [(0, 'left'), (1680, 'right')]


def verify(swift):
    button = swift.split('private final class PeekButton: UIButton {')[1].split('final class RideNote:')[0]
    binding = button.split('func update(_ row: PeekRow) {')[1].split('func measure(')[0]
    assert not re.search(r'\.tintColor\s*=|\.textColor\s*=|UIImage\(systemName:', binding), \
        'The settled row must not retint symbols or labels during a landmark flip.'
    assert 'happyStatus.image = Self.chair' in button and 'otherStatus.image = Self.circle' in button
    assert 'happyWish.image = Self.check' in button and 'happyRequest.text = "Happy"' in button
    for item in ['Status', 'Wish', 'Request']:
        assert 'happy' + item + '.isHidden = !happy' in binding
        assert 'other' + item + '.isHidden = happy' in binding
    assert 'otherRequest.text != row.text' in binding and 'lastGlyph != row.glyph' in binding
    assert 'accessibilityLabel = row.spoken' in binding and 'self.open?(row.rider)' in button
    assert 'peekScroll.accessibilityElements = ordered.map' in swift
    assert 'let cell: PeekButton' in swift and 'cells[row.rider]' in swift
    for label in ['Peek binding', 'Peek order']:
        assert 'ClarityTiming.begin("' + label + '")' in swift


verify(note)
for fault in ['otherRequest.isHidden = happy', 'accessibilityLabel = row.spoken',
              'happyWish.image = Self.check', 'lastGlyph != row.glyph']:
    try:
        verify(note.replace(fault, ''))
    except AssertionError:
        continue
    raise AssertionError('Missed row mutation ' + fault)
print('Concert 48 tick 1680 binding, speech, order and four negative controls passed.')
