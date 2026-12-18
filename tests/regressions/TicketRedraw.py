"""INV-173. A preview cannot repaint the ticket paper or reformat an unchanged count."""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
source = (root / 'app/Render/Story/CompletionTicket.swift').read_text()


def check(code):
    update = code.split('func update(_ reading:', 1)[1].split('private func typeset', 1)[0]
    assert 'ink.setNeedsDisplay()' in update and '\n        setNeedsDisplay()' not in update, \
        'A ticket change still repaints the static paper'
    assert 'if changedMoves || changedLights { ink.setNeedsDisplay() }' in update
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
for removed in ['changedMoves || changedLights', 'if key == displayed { return }', 'if counts.count >= 100',
                'projection: projection, width: bounds.width', 'addSubview(count)', 'receipt.punched(',
                'if !Art.playing', 'onStamp?()']:
    try:
        check(source.replace(removed, ''))
    except AssertionError:
        continue
    raise AssertionError('Undetected ticket mutation ' + removed)
print('INV-173 ticket PASS · separate paper and ink, bounded counts, speech and eight controls')
