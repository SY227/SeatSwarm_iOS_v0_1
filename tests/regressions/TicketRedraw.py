"""INV-173. A preview cannot repaint the ticket paper or reformat an unchanged count."""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
source = (root / 'app/Render/Story/CompletionTicket.swift').read_text()


def check(code):
    update = code.split('func update(_ reading:', 1)[1].split('private func typeset', 1)[0]
    assert 'ink.setNeedsDisplay()' in update and '\n        setNeedsDisplay()' not in update, \
        'A ticket change still repaints the static paper'
    # The receipt and each lantern have their own ink. Only a stamp transition
    # or a newly visible/empty cast can change the ticket overlay here.
    body = update.split('private func showLanterns',1)[0]
    assert body.count('ink.setNeedsDisplay()') == 1
    assert 'if wasStamped != stamped || emptyChanged { ink.setNeedsDisplay() }' in body
    assert 'let emptyChanged = lights.isEmpty != reading.pips.isEmpty' in body
    assert 'if changedMoves {' in body and 'strip.setNeedsDisplay()' in body
    assert 'if changedLights { showLanterns(reading.pips) }' in body
    assert 'if wasStamped != stamped { setNeedsLayout() }' in update
    assert 'if changedCount || changedPreview { typeset() }' in update
    assert 'count.attributedText = formatted' in code and 'if key == displayed { return }' in code
    assert 'if let hit = counts[key]' in code and 'if counts.count >= 100' in code
    assert 'CountKey(happy: current, total: lights.count, projection: projection, width: bounds.width)' in code
    assert 'let span = ClarityTiming.begin("Ticket ink")' in code
    assert 'let span = ClarityTiming.begin("Ticket paper")' in code
    assert 'if !Art.playing' in code and 'layer.displayIfNeeded()' in code
    assert 'UIGraphicsImageRenderer' not in code and '.shouldRasterize' not in code
    paper, ink = code.split('private func drawInk(', 1)
    assert 'Stationery.parchment' in paper and 'Stationery.parchment' not in ink
    assert 'receipt.punched(' in ink and 'receipt.dotted(' in ink and 'lantern(at:' in ink
    assert 'addSubview(count)' in paper and 'count.accessibilityIdentifier = "ride.count"' in paper
    assert 'accessibilityValue = "Preview uncertain. " + reason.spoken' in update
    assert 'if started && stamped && superview != nil { onStamp?() }' in update
    assert 'if changed && !reduced { Stationery.squash' in update


check(source)
for removed in ['if wasStamped != stamped || emptyChanged', 'lights.isEmpty != reading.pips.isEmpty',
                'strip.setNeedsDisplay()', 'if changedLights { showLanterns(reading.pips) }', 'if key == displayed { return }', 'if counts.count >= 100',
                'projection: projection, width: bounds.width', 'addSubview(count)', 'receipt.punched(',
                'if !Art.playing', 'onStamp?()']:
    try:
        check(source.replace(removed, ''))
    except AssertionError:
        continue
    raise AssertionError('Undetected ticket mutation ' + removed)
try:
    check(source.replace('let changedMoves =', 'ink.setNeedsDisplay()\n        let changedMoves ='))
except AssertionError:
    pass
else:
    raise AssertionError('Redundant ink invalidation survived')
print('INV-173 ticket PASS · separate paper, receipt, lantern and stamp ink, bounded counts and speech')
