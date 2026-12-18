"""Keep artwork preparation at room entry. Reuse only matching paper, scale included."""
from pathlib import Path

source = (Path(__file__).resolve().parents[2]/'app/Render/Story/RideNote.swift').read_text()


def check(code):
    prepare = code.split('func prepareDetails(_ room: State) {', 1)[1].split('preparedDetails = room.stage', 1)[0]
    draw = code.rsplit('override func draw(_ rect: CGRect) {', 1)[1]
    assert 'preparePaper()' in prepare, 'Static paper painting must be prepared before the first selection'
    assert 'paperScale == contentScaleFactor' in prepare and 'paperLaneHeight == lane.height' in prepare
    loop = prepare.split('for rider in room.stage.cast {', 1)[1]
    assert 'preparePaper()' in loop.split('update(original,', 1)[0]
    assert 'preparePaper()' in loop.split('update(original,', 1)[1]
    assert 'paperPages.removeAll' in prepare
    warm = code.split('private func preparePaper() {', 1)[1].split('private func paintPaper(', 1)[0]
    assert warm.index('guard !Art.playing') < warm.index('UIGraphicsImageRenderer(')
    assert 'paperPages.count < 12' in warm and 'format.scale = key.scale' in warm
    assert 'paperPages[key] == nil' in warm and 'Art.rendering()' in warm
    assert 'width: bounds.width, height: bounds.height, scale: contentScaleFactor' in code
    assert 'ClarityTiming.begin("Note paper draw")' in draw
    assert 'paperPages[paperSize]' in draw and 'image.draw(in: bounds)' in draw
    assert 'UIGraphicsImageRenderer' not in draw and 'preparePaper()' not in draw
    assert 'paintPaper(g)' in draw and 'Stationery.parchment(page, in: bounds, context: g)' in code


check(source)
for removed in ['!Art.playing', 'scale: contentScaleFactor', 'paperPages.count < 12',
                'image.draw(in: bounds)', 'paintPaper(g)', 'paperPages.removeAll']:
    try:
        check(source.replace(removed, ''))
    except (AssertionError, ValueError):
        continue
    raise AssertionError('Paper mutation survived ' + removed)
print('INV-162 paper cache PASS · entry guard, scale, bounds, fallback and six negative controls')
