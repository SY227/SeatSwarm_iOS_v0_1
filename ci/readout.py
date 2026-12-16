"""Guard the wiring between the simulation, renderer, UIKit and device audit."""
import json
from pathlib import Path
import re
from wave import open as open_wave

root = Path(__file__).resolve().parents[1]
app = root / 'app'
graphics = app / 'Render' / 'Gameplay'
scene = (graphics / 'RideScene.swift').read_text()
control = (app / 'RideController.swift').read_text()
tour = (app / 'Debug' / 'Tour.swift').read_text()
all_art = '\n'.join(p.read_text() for p in graphics.glob('*.swift'))
core = '\n'.join(p.read_text() for p in (root / 'core').glob('*.swift'))
bindings = {
    'shared sign forecast': ('cabin.signs.reading = reading', 'target: hand?.target', 'onReading?(reading, reduced)'),
    'replay metrics': ('satisfiedMask:', 'preview: reading.previewHappy'),
    'sign visibility': ('cabin.signs.mode = preferences.signs',),
    'clipped target input': ('cabin.playFrame.contains',),
}
for feature, tokens in bindings.items():
    for token in tokens:
        assert token in scene, (feature, token)
assert 'selectedTick' not in scene, 'A selected rider must not expire'
assert not re.search(r'\b(?:RuleReadout|SignMode|SignLayout|SKCameraNode|UIKit)\b', core)
assert not re.search(r'\b(?:UILabel|SKLabelNode|CATextLayer|UITextView)\b', all_art)
for required in ('note.update(reading', 'completionTicket.update(reading', 'note.place(in: plan)',
                 'completionTicket.place(in: plan)', 'frameAudit.install', 'game.entryHeld = false'):
    assert required in control, required
for required in ('noHUD(in: canvas)', 'RuleArt.badgesReadable()', 'game.hasNoOverlay()', 'verifyGeometry('):
    assert required in tour, required
assert 'canvas.bounds, banner: true' not in control
assert 'panel.frame = CGRect(' in (app / 'Render/Story/RideCards.swift').read_text()
sounds = app / 'Assets' / 'Sound'
assert not list(sounds.glob('score-*.m4a'))
for name in ('ruleTick', 'ruleChord', 'stamp'):
    with open_wave(str(sounds / f'{name}.wav')) as clip:
        assert 0 < clip.getnframes() / clip.getframerate() < .30 and clip.getnchannels() == 1
        assert any(clip.readframes(clip.getnframes())), f'Empty accent {name}'
# Ensure every live seat can actually display a wish, and guarantee the
# training route matches the instructions seen at the first three stops.
rooms = [json.loads(p.read_text()) for p in sorted((root / 'content/stages').glob('*/*.json'))]
assert len(rooms) == 48
assert len({json.dumps(r['graph']['layout'], sort_keys=True) for r in rooms}) >= 6
for room in rooms:
    cast = room['cast']
    assert sorted(cast) == sorted(n for n in room['initial'] if n is not None), room['id']
    for i in cast:
        requests = room['rules'][i] + room['today'][i]
        assert 1 <= sum(t.endswith('!') for t in requests) <= 3, (room['id'], i)
        assert room['roles'][i].strip(), (room['id'], i)
by_id = {r['id']: r for r in rooms}
assert 'parent!' in by_id[1]['rules'][5] and by_id[1]['tutorial']
assert any(t.startswith('avoid(') and t.endswith('!') for wishes in by_id[2]['today'] for t in wishes)
assert any(t == 'window!' for wishes in by_id[3]['rules'] for t in wishes)
print('Verified shared readout, input bounds, 3 accents and mandatory signs for all 48 stops.')
