"""INV-210: Preserve cue timing, actual settling and the two choices on arrival."""
from pathlib import Path
root = Path(__file__).resolve().parents[2]
control = (root/'app/RideController.swift').read_text()
scene = (root/'app/Render/Gameplay/RideScene.swift').read_text()
cards = (root/'app/Render/Story/RideCards.swift').read_text()
world = (root/'app/Render/Gameplay/VenueLayers.swift').read_text()
audio = (root/'app/Audio/BusAudio.swift').read_text()
assert 'arrival.show(' in control and 'game.settledTicks' in control, 'missing live happy and settling feedback'
assert 'Hold to hurry' in cards and 'journey.fast' in control
assert 'if oldHappy != bus.happy' in scene and 'sound.setHappy(bus.happy)' in scene
assert 'mixer.settle(value) { cue("happy"' in audio and 'cabin.resolve()' in scene
assert 'runningTime - endTime >= 0.32' in scene and 'settledTicks >= Ride.hz * (room.stage.isTutorial ? 4 : 5)' in (root/'flow/RideRules.swift').read_text()
assert 'ArrivalFeedback.nextView' in world and 'if let preview' in world
assert 'destination?.title' in control and 'primary: true' in control
assert 'style.subtitle' in cards and 'isHighlighted' in cards and 'equalToConstant: 44' in cards
assert 'CABasicAnimation(' in cards and 'guard !reduced' in cards
access = (root/'app/Input/SeatAccess.swift').read_text()
assert '$0 is ArrivalTicket' in access, 'Arrival absent from the VoiceOver order'
assert 'prompt + " Arriving…"' in scene
print('INV-210 PASS · live settling, cue, telegraph, hurry, result and timing wiring')
