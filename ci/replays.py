"""Validate the complete INV-165 table and retain both stamp times per launch."""
from pathlib import Path
import csv
import re
import math
import sys


def check(rows):
    measured = {}
    errors = []
    ticks = (Path(__file__).resolve().parents[1]/'replays/golden/ride.hashes').read_text().splitlines()
    reference = f'SEAT_QA_PASS {len(ticks)} {ticks[-1]}'
    for config, index, golden, probe in rows:
        key = config, int(index)
        if key in measured:
            raise ValueError('Duplicate replay '+str(key))
        match = re.fullmatch(r'PASS .*commits=2 own=1 outside=1 worse=1 chains=1 .*'
                             r'dispatchCPUus=([\d.]+),([\d.]+) stampDispatchMS=([\d.]+),([\d.]+)', probe)
        if not match or not re.fullmatch(r'SEAT_QA_PASS [1-9]\d* [a-f0-9]+', golden) or golden != reference:
            errors.append((key, golden, probe))
            measured[key] = 'FAIL'
            continue
        a,b,x,y = map(float, match.groups())
        if not all(math.isfinite(t) and t >= 0 for t in (a,b,x,y)) or max(x,y) > 100:
            errors.append((key, x, y))
        measured[key] = f'{x:.2f} / {y:.2f} | {max(a,b):.2f}'
    expected = {(c,i) for c in ('Release','Debug') for i in range(1,21)}
    if set(measured) != expected:
        raise ValueError('Missing or extra observations '+str(expected ^ set(measured)))
    print('| Run | Debug ms | CPU µs | Release ms | CPU µs |')
    print('|---:|---:|---:|---:|---:|')
    for index in range(1,21):
        print('|',index,'|',measured['Debug',index],'|',measured['Release',index],'|')
    if errors:
        raise ValueError('INV-165 failures '+repr(errors))
    print('INV-165 complete · 20 golden replays and 40 landings per configuration.')


if __name__ == '__main__':
    with Path(sys.argv[1]).open() as stream:
        check(csv.reader(stream,delimiter='\t'))
