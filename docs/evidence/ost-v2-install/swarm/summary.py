"""Aggregate independent simulator trials. Refuse missing, repeated or cross-revision profiles."""
import hashlib
import json
import math
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[4]/'ci'))
import ost_runtime as audit


def summarize(root):
    observed = set()
    overruns = []
    revision = None
    rows = []
    for preset in 'ABC':
        markers = list(root.rglob(preset+'.result'))
        if len(markers) != 1:
            raise ValueError(f'Expected one result for {preset}, got {len(markers)}')
        marker, = markers
        expected = marker.read_text().strip().split()[0]
        rejected = False
        for name in [*audit.VENUES, 'rush']:
            folder = marker.parent/preset/name
            missing = [file for file in ('ClarityTiming.json', 'FrameWork.json', 'Profile.json', 'source.json')
                       if not (folder/file).is_file()]
            if missing:
                raise ValueError(f'Missing live trace {preset}/{name}: {", ".join(missing)}')
            raw = (folder/'ClarityTiming.json').read_bytes()
            key = hashlib.sha256(raw).digest()
            if key in observed:
                raise ValueError('Duplicate live trial '+str(folder))
            observed.add(key)
            try:
                current = audit.profile(folder,preset)
            except audit.LosingTrial as error:
                overruns.append(f'{preset}/{name} {error}')
                rejected = True
                current = json.loads((folder/'source.json').read_bytes())['commit']
            if revision is None:
                revision = current
            if current != revision:
                raise ValueError('Mixed live revisions')
            data = json.loads(raw)
            waits = sorted(data['audioWait'])
            counts = data['counters']
            rows.append([preset, name, len(waits), round(waits[math.ceil(len(waits)*.99)-1],3),
                         round(max(waits),3), counts['staleCues'], counts['mixCalm'], counts['mixRipple'],
                         counts['mixFinale'], counts['mixDucked'], counts['duckRelease'], counts.get('mixUnsafe',0)])
        if expected != ('REJECTED' if rejected else 'PASS') or (preset=='A' and rejected):
            raise ValueError('Inconsistent preset outcome '+preset)
    if len(observed) != 21:
        raise ValueError(f'Expected 21 live traces, got {len(observed)}')
    print('## OST v2 live profiles')
    print('| Preset | Route | Cues | Wait p99 ms | Max ms | Dropped | Calm | Ripple | Finale | Ducked | Restored | Unsafe |')
    print('|'+' --- |'*12)
    for row in rows:
        print('| '+' | '.join(map(str,row))+' |')
    # Preserve comparison verdicts and all measurements. A complete release
    # still requires every recorded route, including both controls, in budget.
    if overruns:
        raise ValueError('Over-budget live traces ' + ', '.join(overruns))
    print('INV-192/193 · 21 distinct traces verified for',revision or 'local sources')


if __name__ == '__main__':
    try:
        summarize(Path(sys.argv[1]))
    except (OSError, ValueError) as error:
        sys.exit('FAIL INV-204 · ' + str(error))
