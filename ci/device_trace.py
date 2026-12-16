"""Audit aligned, monotonic Instruments exports. No simulator substitution."""
import argparse
import bisect
import csv
import math
from pathlib import Path
import tempfile


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def verify(frames, spans, out, device):
    if not device.startswith('iPhone') or 'simulator' in device.lower():
        raise ValueError('Name the actual physical iPhone model used for this capture.')
    intervals = sorted((float(s['start_seconds']),float(s['end_seconds']),s['name'].strip())
                       for s in read(spans))
    if not intervals or any(not name or not math.isfinite(a+b) or b<=a for a,b,name in intervals):
        raise ValueError('Missing or invalid Points of Interest intervals')
    starts = [a for a,b,name in intervals]
    times = [float(row['seconds']) for row in read(frames)]
    if not times or times[-1]-times[0]<302 or not all(math.isfinite(x) for x in times):
        raise ValueError('Capture at least 302 seconds with two seconds of warm-up')
    samples, misses, slow = [], [], [0]*5
    for a,b in zip(times,times[1:]):
        if b<=a:
            raise ValueError('Frame callbacks must be strictly monotonic')
        age = a-times[0]-2
        if not 0<=age<300:
            continue
        dt = (b-a)*1000
        samples.append(dt)
        if dt<=33:
            continue
        slow[int(age//60)]+=1
        end = bisect.bisect_left(starts,b)
        names=sorted({n for left,right,n in intervals[:end] if right>a})
        misses.append((device, format(a,'.9f'),format(dt,'.5f'),' | '.join(names)))
    if not samples:
        raise ValueError('No intervals after warm-up')
    with out.open('w', newline='',encoding='utf-8') as stream:
        writer = csv.writer(stream,lineterminator='\n')
        writer.writerow(['device','start_seconds','interval_ms','overlapping_signposts'])
        writer.writerows(misses)
    p95=sorted(samples)[math.ceil(.95*len(samples))-1]
    unknown=[row for row in misses if not row[-1]]
    print(f"{device} · {len(samples)} intervals · p95 {p95:.3f} ms · peak {max(samples):.3f} ms · >33 ms {slow} · unattributed {len(unknown)}")
    return not unknown and p95<=16.7 and max(samples)<=50 and max(slow)<=1


def self_test():
    with tempfile.TemporaryDirectory() as temp:
        root=Path(temp)
        frames,spans,out=[root/name for name in ('frames.csv','spans.csv','summary.csv')]
        samples=[i/60 for i in range(18123)]
        del samples[211]
        frames.write_text('seconds\n'+''.join(f'{t:.9f}\n' for t in samples))
        spans.write_text('start_seconds,end_seconds,name\n3.5,3.6,Texture load\n')
        assert verify(frames,spans,out,'iPhone synthetic test')
        assert read(out)[0]['overlapping_signposts']=='Texture load'
        spans.write_text('start_seconds,end_seconds,name\n3,3.5,Texture load\n')
        assert not verify(frames,spans,out,'iPhone synthetic test')
        assert not read(out)[0]['overlapping_signposts']
        del samples[240:245]
        frames.write_text('seconds\n'+''.join(f'{t:.9f}\n' for t in samples))
        spans.write_text('start_seconds,end_seconds,name\n2.9,4.3,Texture prewarm\n')
        assert not verify(frames,spans,out,'iPhone synthetic test')


if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--self-test',action='store_true')
    p.add_argument('--device')
    p.add_argument('--frames',type=Path)
    p.add_argument('--signposts',type=Path)
    p.add_argument('--out',type=Path,default=Path('hitches.csv'))
    a=p.parse_args()
    if a.self_test:
        self_test()
    elif not all((a.device,a.frames,a.signposts)):
        p.error('Provide --device, --frames and --signposts.')
    elif not verify(a.frames,a.signposts,a.out,a.device):
        raise SystemExit('INV-68 or INV-85 failed. Inspect the interval report.')
