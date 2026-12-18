"""Check the rejected Rush variants in isolation and compare the recorded survival curve."""
import argparse
from pathlib import Path
import subprocess
import tempfile
from unittest.mock import patch

import clarity_lint


ROOT = Path(__file__).resolve().parents[1]
PROOF = ROOT / 'docs/evidence/build10/swarm/pacing'
SCENE = 'app/Render/Gameplay/RideScene.swift'
RUSH = 'core/Rush.swift'


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_variants():
    sources = {p: (ROOT / p).read_bytes() for p in (RUSH, SCENE)}
    grace = b'remainingTicks += bonus.graceTicks'
    tempo = b'Ride.rushOpeningSeconds - (index - 1)'
    require(grace in sources[RUSH] and tempo in sources[RUSH], 'A pacing changed')
    clarity_lint.numerals()
    print('A escalating tempo, typed grace, INV-56 pass')
    for name in ('B', 'C'):
        with tempfile.TemporaryDirectory(prefix='seat-pacing-') as tmp:
            root = Path(tmp)
            for path, data in sources.items():
                (root / path).parent.mkdir(parents=True, exist_ok=True)
                (root / path).write_bytes(data)
            delta = PROOF / (name + '.patch')
            subprocess.run(['git', 'apply', '--whitespace=error-all', delta], cwd=root, check=True)
            rush = (root / RUSH).read_bytes()
            require(grace not in rush, 'Rejected control still grants time')
            if name == 'B':
                raw = clarity_lint.COMMENT.sub('', (root / SCENE).read_text())
                code = clarity_lint.QUOTED.sub('""', raw)
                require(tempo in rush and 'previous * effect.chain.count' in code, 'Missing B multiplier')
                with patch.dict(clarity_lint.SWIFT, {SCENE: raw}), patch.dict(clarity_lint.CODE, {SCENE: code}):
                    try:
                        clarity_lint.numerals()
                    except ValueError as error:
                        require(str(error) == 'SpriteKit text in ' + SCENE, 'Wrong B rejection')
                        print('B rejected by INV-56.', error)
                    else:
                        raise ValueError('B survived the gameplay numeral check')
            else:
                require(tempo not in rush and b'let seconds = Ride.rushOpeningSeconds\n' in rush,
                        'Missing constant pace control')
                require((root / SCENE).read_bytes() == sources[SCENE], 'C altered rendering')
                print('C fixed opening interval with cosmetic chains')
            subprocess.run(['git', 'apply', '-R', delta], cwd=root, check=True)
            restored = {p.relative_to(root).as_posix(): p.read_bytes() for p in root.rglob('*') if p.is_file()}
            require(sources == restored, 'Failed to restore A')
            print(name, 'removed. All trial sources match A byte for byte.')


def curve(text):
    return [line[line.index('PACING '):].strip() for line in text.splitlines() if 'PACING ' in line]


def check_curve(log):
    recorded = curve((PROOF / 'curves.log').read_text())
    require(len(recorded) == 18 and recorded[0].startswith('PACING cohort 192 venues 6 '),
            'Expected 16 waves across six venues')
    if log:
        require(curve(log.read_text()) == recorded, 'Live Swift curve differs from recorded results')
    rows = [list(map(int, line.split()[1:])) for line in recorded[2:]]
    previous = [192, 192, 192]
    for wave, row in enumerate(rows, 1):
        require(len(row) == 12 and row[0] == wave and min(row) >= 0, 'Bad pacing row')
        require(all(0 < now <= prior for now, prior in zip(row[2:5], previous)), 'Resurrected cohort')
        require(row[3] <= row[2] and row[8] <= row[7] and row[10] >= 24, 'Inconsistent control')
        previous = row[2:5]
    require(rows[6][2] == 192 and rows[11][2] < 192, 'Unexpected early wall or missing late pressure')
    a, c, saves, forks, chains, replays = (sum(row[i] for row in rows) for i in range(5, 11))
    require(a > c and forks > 0 and chains > 0, 'Missing strategic depth or chain activity')
    print(f'Choices per wave A {a}/384, C {c}/384. {saves} saves, {forks} same-length forks, {replays} replays.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--compare', type=Path, help='Output of swift test --filter PacingTests')
    args = parser.parse_args()
    check_variants()
    check_curve(args.compare)
