"""Regression checks for the play layer and the player-controlled HUD exceptions."""
from pathlib import Path
import re
root = Path(__file__).resolve().parents[1]
app = root/'app'
scene = (app/'Render/Gameplay/RideScene.swift').read_text()
control = (app/'RideController.swift').read_text()
gallery = '\n'.join(p.read_text() for p in (app/'Render/Gameplay').glob('*.swift'))
checks = {
    '44': 'RuleReadout(' in scene,
    '45': 'RiderSigns' in gallery and 'case .avoid' in (root/'flow/RuleReadout.swift').read_text(),
    '46': 'playFrame' in gallery,
    '47': 'satisfiedMask' in scene and 'satisfiedMask' not in (root/'core/Types.swift').read_text(),
    '48': 'target: hand?.target' in scene,
    '49': any('FloorPlan' in p.read_text() for p in (root/'core').glob('*.swift')),
    '50': 'playFrame.contains' in scene,
    '51': 'roofOff' in gallery,
    '52': '44' in (root/'tools/check_curve.py').read_text(),
    '53': 'selectedTick' not in scene and 'RideNote()' in control,
    '54': 'CompletionTicket()' in control,
    '55': 'sign' in gallery.lower() and 'reduced' in gallery,
    '56': not re.search(r'\b(?:UILabel|SKLabelNode|CATextLayer|UITextView)\b', gallery),
    '57': 'PlayWindow(' in control and 'frameAudit.install' in control,
    '58': 'completionTicket.update' in control and 'previewHappy' in scene,
    '59': 'game.entryHeld = false' in control and 'canvas.bounds, banner: true' not in control,
}
misses = [f'INV-{key}' for key, ok in checks.items() if not ok]
assert not misses, f'Integration requirements missing: {", ".join(misses)}'
assert not list((app/'Assets/Sound').glob('score-*.m4a'))
print('Live readout integration checks passed. Run the Swift properties and the simulator audit for behavior.')
