"""D89. Run A and both rejected controls against identical drops and shipped cutouts."""
import argparse
from contextlib import contextmanager
from dataclasses import dataclass
import json
import math
from pathlib import Path
import re
import subprocess
import tempfile

import readability

ROOT = Path(__file__).resolve().parents[1]
RECORD = ROOT / 'docs/evidence/build10/swarm/feel'
MOTION = 'flow/RiderMotion.swift'
HAPTICS = 'flow/Haptics.swift'
TUNING = json.loads((ROOT / 'tuning/default.json').read_bytes())
GAME = ROOT / 'app/Render/Gameplay'
# Same safe rectangles as ClarityCanvas in ci/ClarityShots.swift and PlayWindow in DioramaCamera.
VIEWS = {'iPhone': (750, 382, False), 'SE': (667, 375, False),
         'iPad': (1376, 1007, True), 'narrow': (458, 1007, True)}
STOPS = (1, 9, 25, 41)
STAGES = {s['id']: s for p in (ROOT / 'content/stages').rglob('*.json')
          if (s := json.loads(p.read_bytes()))['id'] in STOPS}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


@contextmanager
def variant(label):
    original = {name: (ROOT / name).read_bytes() for name in [MOTION, HAPTICS]}
    with tempfile.TemporaryDirectory(prefix='seat-motion-') as tmp:
        trial = Path(tmp)
        (trial / 'flow').mkdir()
        for name, data in original.items():
            (trial / name).write_bytes(data)
        if label != 'A':
            change = RECORD / (label + '.patch')
            subprocess.run(['git', 'apply', '--whitespace=error-all', change], cwd=trial, check=True)
            require((trial / MOTION).read_bytes() != original[MOTION], 'Missing motion control')
            require(((trial / HAPTICS).read_bytes() == original[HAPTICS]) == (label == 'B'),
                    'Unexpected haptic control')
        yield trial
        if label != 'A':
            subprocess.run(['git', 'apply', '-R', change], cwd=trial, check=True)
        restored = {str(p.relative_to(trial)): p.read_bytes() for p in (trial / 'flow').rglob('*') if p.is_file()}
        require(restored == original, 'Failed to reverse control ' + label)


@dataclass(frozen=True)
class Pose:
    progress: int
    width: int
    height: int
    rise: int
    lean: int


def run(trial):
    output = trial / 'study'
    stages = [ROOT/'stageio'/f for f in ['StageCatalog.swift', 'StageCurve.swift', 'FrozenLanterns.swift']]
    subprocess.run(['swiftc', '-swift-version', '5', '-parse-as-library', '-whole-module-optimization',
                    *sorted((ROOT / 'core').glob('*.swift')), *stages, trial/MOTION, trial/HAPTICS,
                    ROOT/'ci/FeelStudy.swift', '-o', output], check=True, cwd=ROOT)
    raw = subprocess.check_output([output], cwd=ROOT, text=True)
    poses, traces, pulses = {}, {}, []
    for line in raw.splitlines():
        fields = line.split()
        if fields[0] == 'TRACE':
            stop, count, ticks, digest = map(int, fields[1:])
            stage = STAGES[stop]
            require(count == len(stage['cast']) * (len(stage['graph']['seats']) - 1), 'Missing drops')
            require(ticks == TUNING['animTicks'] == 24, 'Commit delay drift')
            traces[stop] = count, ticks, digest
        elif fields[0] == 'POSE':
            frames = poses.setdefault(fields[1], [])
            require(len(frames) == int(fields[2]), 'Pose sample lost')
            frames.append(Pose(*map(int, fields[3:])))
        elif fields[0] == 'PULSES':
            pulses = fields[1].split(',')
        else:
            raise ValueError('Unexpected study output ' + line)
    require(sorted(traces) == list(STOPS), 'Incomplete room traces')
    return poses, traces, pulses


def unit(width, height, tablet):
    share = 0.66 if tablet or width <= 700 else 0.61
    if tablet and width < 600:
        available = height - 5 - min(300, math.floor(height * 0.34)) - 8 - 106
        return min(math.ceil(width * share) / 1849, available / 1200)
    return min((width - 226) / 1849, width * share / 1849, (height - 67) / 1200)



def clearance(device, stop):
    """At overview, include the 56 pt hit squares as well as every ring texture."""
    width, height, tablet = VIEWS[device]
    scale = unit(width, height, tablet)
    graph = STAGES[stop]['graph']
    pitch = graph['layout']['pitch']
    if tablet and width < 600:
        span = math.ceil(width * 0.66)
        bottom = height - 5 - min(300, math.floor(height * 0.34))
        depth = min(bottom - 8 - 106, span * 1200 / 1849 * 1.8)
        y = max(106, min((height-depth)/2, bottom-8-depth))
        gutter = min(y - (54+44), bottom - y - depth)
    else:
        span = math.ceil(min(width - 226, width * (0.66 if tablet or width <= 700 else 0.61)))
        depth = height - 67
        side = min(204 if tablet else 150, math.floor((width-span)/2) - 13)
        gutter = min((width-span)/2 - 5 - side, (height - depth - 5) - 54)
    half = max(56, scale * pitch) / 2
    for seat in graph['seats']:
        x = abs(seat['x'] - 1849 / 2) * scale
        y = abs(seat['y'] - 1200 / 2) * scale
        require(x + half <= span / 2 and y + half <= depth / 2, 'Padded target escaped aperture')
    require(gutter >= 7.999, 'Controls entered seat aperture')
    return gutter

def outlines():
    """Use every occupied scan line of each of the 16 bundled transparent cutouts."""
    source = (GAME / 'RiderFeel.swift').read_text()

    def values(key):
        section = source.split('let ' + key + ':')[1].split('=', 1)[1].split(']', 1)[0]
        return list(map(float, re.findall(r'-?\d+\.?\d*', section)))

    up, down = values('upright'), values('crouch')
    require(len(up) == 8 and len(down) == 48, 'Rider posture table changed')
    lut = bytes(i >= 128 for i in range(256))
    for rider, name in enumerate(readability.NAMES):
        for happy in [True, False]:
            sx, sy, angle, dx, dy, _ = ((up[rider], up[rider], 0, 0, 0, 0)
                                      if happy else down[6 * rider:6 * rider + 6])
            c, s = math.cos(angle), math.sin(angle)
            rows = readability.rgba(readability.CAST / (name + ('0.png' if happy else '1.png')))
            points = []
            for j, row in enumerate(rows):
                mask = row[3::4].translate(lut)
                if 1 not in mask:
                    continue
                for i in (mask.find(b'\1'), mask.rfind(b'\1')):
                    x = (i + 0.5 - 443 * 0.5) * sx
                    y = (443 * 0.96 - j - 0.5) * sy
                    points.append((x * c - y * s + dx, x * s + y * c + dy))
            require(points, 'Empty sprite')
            yield ('happy' if happy else 'frown') + str(rider), points


def outline_box(points, pose, happy, breath, facing, tip, shift, angle):
    # Evaluate the two extrema of the breathing cycle, with all facing options.
    size = 236 * (1 if happy else 0.963) / 443
    xscale = facing * size * pose.width / 1000
    yscale = size * breath * pose.height / 1000
    tilt = tip * pose.lean / 1000 + angle + (0.022 if breath > 1 else -0.022)
    c, s = math.cos(tilt), math.sin(tilt)
    xs = [x * xscale * c - y * yscale * s for x, y in points]
    ys = [x * xscale * s + y * yscale * c for x, y in points]
    top = 112 - pose.rise
    return min(xs)+shift, top-max(ys), max(xs)+shift, top-min(ys), yscale * 443 / breath


def directions(key):
    happy = key.startswith('happy')
    name = readability.NAMES[int(key[-1])]
    if name == 'cat':
        for sign in (-1, 1):
            for tip in (-1, 1):
                yield sign, tip, sign * 9, 0 if happy else -sign * 0.045
    elif name in ('duckling', 'parentDuck'):
        for sign in (-1, 1):
            facing = sign if name == 'duckling' and not happy else -sign
            yield facing, 1, sign * (9 if happy else 5), -sign * (0.068 if happy else 0.038)
    elif name == 'bunny':
        for tip in (-1, 1):
            yield 1, tip, 0, 0
    else:
        yield 1, 1, 0, 0


def projected(poses, cast):
    """Record conservative clearance around landings. Intentional crossings during flight are separate."""
    boxes = []
    for key, points in cast:
        require(len(poses[key]) == TUNING['landFrames'] + 1, 'Short landing curve')
        require(poses[key][-1] == Pose(0, 1000, 1000, 0, 0), 'Landing did not settle')
        for frame, pose in enumerate(poses[key]):
            for breath in (0.984, 1.016):
                for direction in directions(key):
                    box = outline_box(points, pose, key.startswith('happy'), breath, *direction)
                    boxes.append((key, frame, box))
    minimum = min(b - t for _, _, (_, t, _, b, _) in boxes)
    for stop in STOPS:
        graph = STAGES[stop]['graph']
        seats = [(seat['x'], seat['y']) for seat in graph['seats']]
        pitch = graph['layout']['pitch']
        # All other seats are conservative candidates, including every possible neighbour and earshot.
        offsets = {(x2 - x, y2 - y, y) for x, y in seats for x2, y2 in seats if (x, y) != (x2, y2)}
        hx, hy = pitch * 0.98 / 2, pitch * 0.90 / 2
        gap, collisions = float('inf'), set()
        for key, frame, (l, t, r, b, height) in boxes:
            rise = poses[key][frame].rise
            for dx, dy, y in offsets:
                clamp = max(0, height - y - 112 + rise)
                clearance = max(l - dx - hx, dx - hx - r, t + clamp - dy - hy, dy - hy - b - clamp)
                gap = min(gap, clearance)
                if clearance < 0:
                    collisions.add((key, frame))
        for device, region in VIEWS.items():
            scale = unit(*region)
            yield device, stop, minimum * scale, gap * scale, len(collisions)


def check_motion(poses):
    for role in ('lead', 'other'):
        progress = [p.progress for p in poses[role]]
        require(len(progress) == 25 and progress[0] == 0 and progress[-1] == 1000,
                'Swap duration or endpoints changed')
        require(all(a < b for a, b in zip(progress, progress[1:])), 'A swap waited or reversed')
    return poses['lead'][12].rise - poses['other'][12].rise


def source_guards():
    checks = {
        'DioramaCamera.swift': ('let pad: CGFloat = 8', 'room.maskNode = aperture',
                                'room.addChild(root)', 'min(300, floor(safe.height * 0.34))'),
        'RiderFeel.swift': ('RiderMotion.lift(', 'RiderMotion.transfer(', 'RiderMotion.land(',
                            'bus.tick - swap.released', 'if !enabled { return .linear('),
        'Cabin.swift': ('feel.motion(', 'pose.xMilli', 'pose.yMilli', 'pose.leanMilli',
                        'pose.progressMilli', 'sin(phase) * 0.016', 'height *= 0.963',
                        'pose.rise', 'var height: CGFloat = 236', '0.5, y: 0.04'),
        'NeighbourRing.swift': ('pitch * 0.98', 'pitch * 0.90'),
        'RideScene.swift': ('haptics.send(.lift,', 'session.dispatch(pending)',
                            'pending.append(.drop(rider, destination))'),
    }
    for name, pieces in checks.items():
        source = (GAME / name).read_text()
        for part in pieces:
            require(part in source, 'Review the motion fixture after changing '+name+' '+part)
    require(sorted(STAGES) == list(STOPS), 'Incomplete viewport census')
    for device in VIEWS:
        for stop in STOPS:
            clearance(device, stop)


def compare(studies, cast):
    lines = []
    reference = studies['A'][1]
    motion = studies['A'][0]
    delayed = dict(motion, lead=[motion['lead'][0], *motion['lead'][:-1]])
    delayed['lead'][-1] = motion['lead'][-1]
    try:
        check_motion(delayed)
    except ValueError as error:
        require(str(error) == 'A swap waited or reversed', 'Wrong delay rejection')
    else:
        raise ValueError('Missed a one-frame stall')
    known = ['lift', 'hoverValid', 'land', 'chainRipple', 'frownSoft', 'stamp']
    neutral = {(d, s): h for d, s, h, _, _ in projected(studies['C'][0], cast)}
    for label in 'ABC':
        poses, traces, pulses = studies[label]
        require(traces == reference, label + ' changed a tick hash or a release time')
        require(pulses == (['land'] if label == 'C' else known), 'Unexpected pulse types ' + label)
        split = check_motion(poses)
        lift = len(set(poses['lift'][:3]))
        require(len(poses['lift']) == 4 and lift == (1 if label == 'C' else 3), 'Lift pulse drift')
        require((split == 0 if label == 'C' else split > 0), 'Missing weighted arc')
        rows = list(projected(poses, cast))
        require(len(rows) == 16, 'Incomplete viewport comparison')
        lines.append(f'FEEL {label} {sum(r[0] for r in traces.values())} releases tick 1 commit +24 '
                     f'first travel +1 lift poses {lift} arc split {split} pulses {len(pulses)}')
        for device, stop, height, gap, contacts in rows:
            baseline = neutral[device, stop]
            floor = max(0 if device == 'narrow' else 44, baseline * 0.99)
            if label != 'B':
                require(height >= floor and gap >= 0 and not contacts, f'{label} {device} {stop} legibility')
            else:
                require(height < floor, 'Cartoon compression escaped the silhouette control')
            lines.append(f'FEEL {label} {device}-{stop} minHeightPt {height:.2f} ringGapPt {gap:.2f} '
                         f'atRiskPoses {contacts} arcSplitPt {unit(*VIEWS[device]) * split:.2f} '
                         f'uiGapPt {clearance(device, stop):.2f}')
        if label == 'B':
            require(any(row[-1] > 0 for row in rows), 'Expected an envelope crossing in the bounce control')
    for stop, (count, _, digest) in reference.items():
        lines.append(f'FEEL stop {stop} drops {count} A=B=C digest {digest}')
    return lines


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--patches', action='store_true', help='Validate and reverse changes without building')
    args = parser.parse_args()
    source_guards()
    studies = {}
    for label in 'ABC':
        with variant(label) as root:
            if not args.patches:
                studies[label] = run(root)
        if args.patches:
            print('PASS', label, 'portable patch boundary and byte-for-byte restoration')
    if args.patches:
        return
    lines = compare(studies, list(outlines()))
    print('\n'.join(lines))
    print('PASS Swarm 3 release timing, motion silhouettes and discarded controls')


if __name__ == '__main__':
    main()
