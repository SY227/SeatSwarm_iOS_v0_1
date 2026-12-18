"""INV-186. Check the real furniture mounts against all campaign graphs and hit boxes."""
from itertools import combinations
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / 'app/Render/Gameplay'
ITEMS = ('collarLantern', 'sharedRibbon', 'paperBoat')
# Width and height of the safe rectangles in ci/ClarityShots.swift. The
# narrow aperture is ceil(458 * .66), as defined by PlayWindow.compact.
VIEWS = {'iPhone': (750, 382, .61), 'SE': (667, 375, .66),
         'iPad': (1376, 1007, .66), 'narrow': (458, 1007, .66)}


def require(flag, reason):
    if not flag:
        raise ValueError(reason)


def geometry(source, stages):
    matches = re.findall(
        r'case \.(\w+):\s*center = CGPoint\(x: (\d+), y: (\d+)\)\s*vertical = (true|false)', source)
    anchors = {v: (int(x), int(y), vertical == 'true') for v, x, y, vertical in matches}
    require(len(matches) == len(anchors) == 6, 'one mount per venue')
    values = {name: float(value) for name, value in
              re.findall(r'let (\w+): CGFloat = ([0-9.]+)', source)}
    icon, spacing = values['icon'], values['spacing']
    require(90 <= icon <= spacing, 'legible, separate pins')
    closest = float('inf')
    cases = 0
    for stage in stages:
        graph = stage['graph']
        layout = graph['layout']
        x, y, vertical = anchors[stage['venue']]
        w, h = layout['width'], layout['height']
        for device, (width, height, fraction) in VIEWS.items():
            aperture = 303 if device == 'narrow' else min(width - 226, width * fraction)
            unit = min(aperture / w, (height - 67) / h)
            radius = max(56 / unit, layout['pitch']) / 2
            for count in range(1, len(ITEMS) + 1):
                for earned in combinations(ITEMS, count):
                    # Rail and square upright pins share one fixed footprint.
                    span = (len(earned) - 1) * spacing
                    along = (max(icon, values['cap']) + span) / 2
                    across = max(icon, values['thickness']) / 2
                    dx, dy = (across, along) if vertical else (along, across)
                    require(dx < x < w - dx and dy < y < h - dy, 'clipped keepsake')
                    for seat in graph['seats']:
                        gap = max(abs(x - seat['x']) - dx, abs(y - seat['y']) - dy) - radius
                        require(gap * unit >= 8, 'keepsake too close to a padded seat target')
                        closest = min(closest, gap * unit)
                    for prop in ('focus', 'doors', 'windows', 'tables'):
                        for rect in layout[prop]:
                            left, top = rect['x'], rect['y']
                            gap = max(left - x - dx, x - dx - left - rect['width'],
                                      top - y - dy, y - dy - top - rect['height'])
                            require(gap > 0, 'keepsake covers ' + prop)
                    cases += 1
    return cases, closest


def check(rail, venue, prewarm):
    for fragment in ('span = CGFloat(items.count - 1) * spacing', 'height: thickness',
                     'width: cap + span', 'vertical ? .pi / 2 : 0',
                     'pin.position = anchor.adding(vertical ? 0 : offset, vertical ? -offset : 0)',
                     'CGSize(width: icon, height: icon)', 'Art.planSize.height - center.y',
                     'pin.zPosition = -8\n', 'rail.zPosition = -8.5', 'Prewarm.keepsake(item)',
                     'rail.isUserInteractionEnabled = false', 'pin.isUserInteractionEnabled = false'):
        require(fragment in rail, 'mount changed ' + fragment)
    entry, updates = venue.split('func draw(', 1)
    require('StoryLedger.carried' in entry and 'KeepsakeRail(venue).install(carried, in: room)' in entry,
            'missing entry snapshot or wrong parent')
    require('add(node, depth: -5)' in entry and 'add(beam, depth: -7)' in entry, 'seat layering changed')
    require('Keepsake' not in updates and 'StoryLedger' not in updates, 'per-frame keepsake work')
    require('SKTexture.preload(pending)' in prewarm and 'pages += Keepsake.allCases.map(Self.keepsake)' in prewarm
            and 'pages.append(KeepsakeArt.rail)' in prewarm, 'missing resident pages')
    for item in ITEMS:
        require(prewarm.count('KeepsakeArt.paint(.' + item + ')') == 1, 'missing art ' + item)
    require('Prewarm.keepsake(' in (GAME.parent/'Story/Postcard.swift').read_text(), 'postcard art differs')
    camera = (GAME/'DioramaCamera.swift').read_text()
    require('room.maskNode = aperture' in camera and 'room.addChild(root)' in camera,
            'rail must share the clipped playfield')
    cabin = (GAME/'Cabin.swift').read_text()
    require('root.addChild(scenery)' in cabin and 'VenueLayers(in: scenery,' in cabin
            and 'max(56 / unit, pitch)' in cabin, 'mount or padded hit geometry drift')


def main():
    rail = (GAME/'RoomFurniture.swift').read_text().split('struct KeepsakeRail {')[1]
    venue = (GAME/'VenueLayers.swift').read_text()
    prewarm = (GAME/'Prewarm.swift').read_text()
    stages = [json.loads(p.read_text()) for p in sorted((ROOT/'content/stages').glob('*/*.json'))]
    require(len(stages) == 48, 'missing campaign rooms')
    check(rail, venue, prewarm)
    cases, gap = geometry(rail, stages)
    bus = next(stage for stage in stages if stage['venue'] == 'bus')
    first = bus['graph']['seats'][0]
    moved = re.sub(r'(case \.bus:\s*center = )CGPoint\([^)]+\)',
                   lambda m: m[1] + f"CGPoint(x: {first['x']}, y: {first['y']})", rail)
    for case in (
        lambda: geometry(moved, [bus]),
        lambda: check(rail.replace('pin.zPosition = -8', 'pin.zPosition = 8'), venue, prewarm),
        lambda: check(rail.replace('isUserInteractionEnabled = false', 'isUserInteractionEnabled = true'),
                      venue, prewarm),
        lambda: check(rail, venue + 'StoryLedger.carried', prewarm),
        lambda: check(rail, venue, prewarm.replace('pages.append(KeepsakeArt.rail)', '')),
    ):
        try:
            case()
        except ValueError:
            continue
        raise ValueError('keepsake negative control survived')
    print(f'INV-186 PASS · {cases} placements, 48 rooms × 4 apertures × 7 sets. '
          f'Minimum padded-seat clearance {gap:.2f} pt. Five controls rejected.')


if __name__ == '__main__':
    main()
