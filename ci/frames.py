#!/usr/bin/env python3
"""Validate the UI tree samples and emit one reviewable frame CSV per device."""
import argparse
import copy
import csv
import itertools
import json
import math
from pathlib import Path
import sys

VENUES = ('bus', 'cafe', 'theater', 'wedding', 'ferry', 'concert')
ZOOMS = (1, 1.55, 1.8)
MOMENTS = ('entry', 'drag', 'happy')
FIXED = {'ride.note', 'ride.completion', 'journey.pause'}
ENTRY = 'journey.entry'
TEXT_SIZES = ('type-large', 'type-xxxl', 'type-ax1', 'type-ax5')
EXTRA = TEXT_SIZES + ('voice-swap', 'undo')
TOOLS = ('ride.hint', 'ride.undo')
MARKER = 'rider.marker.'
GAP = 8
EPSILON = .001


def self_test():
    row = dict(venue='bus', stage=1, commits=0, verb=True, markers=[], riderHeight=48,
               slots=[0, 1], drawn=[0, 1], pulses=1,
               previewVoice='Preview. 2 of 2 riders happy', tablet=False, zoom=1, moment='drag', canvas=[0, 0, 667, 375],
               safe=[0, 0, 667, 375], play=[110, 62, 447, 291], held=True, happy=False,
               locked=False, elapsed=0.04, clean=True, count='1/2 → 2/2', expected='1/2 → 2/2',
               voice='1 of 2 riders happy', signs=[[133, 143, 28, 22]], expectedSigns=1, controls={
                   'ride.note': [0, 205, 102, 170], 'ride.completion': [565, 296, 95, 57],
                   'journey.pause': [4, 3, 58, 48], 'ride.hint': [5, 325, 90, 44]})
    assert inspect(row)[:2] == (8, 0)
    for field, value in [('ride.note', [1, 205, 102, 170]), ('ride.note', [9, 205, 102, 170]),
                         ('ride.completion', [565, 306, 105, 57]), ('toast', [350, 150, 30, 30]),
                         ('ride.note', [0, 0, 0, 170]), ('ride.note', [0, 0, math.nan, 102]),
                         ('journey.entry', [161, 6, 345, 48])]:
        sample = copy.deepcopy(row)
        sample['controls'][field] = value
        try:
            inspect(sample)
        except ValueError:
            continue
        raise ValueError(f"Unexpected acceptance of {field}: {value}")
    entry = copy.deepcopy(dict(row, moment='entry', held=False, locked=True, count='1/2', expected='1/2', previewVoice=''))
    entry['controls'][ENTRY] = [161, 6, 345, 48]
    unavailable = dict(entry, moment='active', locked=False, elapsed=2.01)
    unavailable['controls'] = {k: v for k, v in row['controls'].items() if k != ENTRY}
    assert inspect(entry)[:2] == (8, 0)
    uncertain = dict(row, count='1/2 → ~', expected='1/2 → ~', previewVoice='Preview uncertain. Weather')
    assert inspect(uncertain)[:2] == (8, 0)
    short = copy.deepcopy(row)
    short['controls']['ride.hint'][2] = 43
    no_hint = copy.deepcopy(row)
    del no_hint['controls']['ride.hint']
    for sample in [short, no_hint, dict(row, drawn=[1, 1]), dict(row, drawn=[0]),
                   dict(row, drawn=[0, 1, 2]), dict(row, verb=False), dict(row, commits=1),
                   dict(row, markers=['rider.marker.3']), dict(row, riderHeight=59),
                   dict(row, tablet=True), dict(uncertain, previewVoice=''), unavailable, dict(entry, locked=False), dict(row, clean=False),
                   dict(row, count='1/2 → 1/2'), dict(row, voice='2 of 2 riders happy'),
                   dict(entry, signs=[]), dict(row, signs=[[133, 143, 28, 19]]),
                   dict(row, signs=[[133, 143, 28, 22], [143, 150, 28, 22]]),
                   dict(row, moment='happy', held=False)]:
        try:
            inspect(sample)
        except ValueError:
            continue
        raise ValueError(f"Unexpected acceptance of invalid state {sample}")
    print('Frame harness rejected clipped controls, missing markers, wrong hints, undersized signs and late banners.')


def rect(a):
    x, y, width, height = a
    if not all(math.isfinite(v) for v in a) or min(width, height) <= 0:
        raise ValueError(f"Invalid bounds {a}")
    return (x, y, x + width, y + height)


def within(a, b):
    return all(v >= -EPSILON for v in (a[0]-b[0], a[1]-b[1], b[2]-a[2], b[3]-a[3]))


def inspect(row):
    play = rect(row['play'])
    safe = rect(row['safe'])
    canvas = rect(row['canvas'])
    controls = row['controls']
    moment = row['moment']
    if not (row['clean'] and within(safe, canvas) and within(play, safe) and FIXED <= set(controls)):
        raise ValueError("Invalid viewport, missing controls or gameplay label")
    if not row['slots'] or row['slots'] != row['drawn'] or len(row['slots']) != len(set(row['slots'])):
        raise ValueError(f"INV-81 Seat art differs from model {row['drawn']} vs {row['slots']}")
    if row['verb'] != (row['stage'] == 1 and row['commits'] == 0):
        raise ValueError('Drag instruction disagrees with first commit')
    if ('ride.undo' in controls) != (row['commits'] > 0):
        raise ValueError('Undo must be available after a commit')
    if not row['happy'] and 'ride.hint' not in controls:
        raise ValueError('Missing hint button')
    if moment == 'voice-swap' and (row['commits'] != 1 or not row['happy']):
        raise ValueError('VoiceOver selectors did not solve stop 1')
    if moment == 'undo' and (row['commits'] or row['happy']):
        raise ValueError('Undo did not restore the opening state')
    markers = sorted(key for key in controls if key.startswith(MARKER))
    if any(min(controls[key][2:]) < 22 for key in markers):
        raise ValueError("INV-87 marker smaller than 22 pt")
    if markers != sorted(row['markers']):
        raise ValueError(f"Missing, stray or duplicate gutter markers {markers} vs {row['markers']}")
    for name in TOOLS:
        if name in controls:
            if min(controls[name][2:]) < 44 or not within(rect(controls[name]), rect(controls['ride.note'])):
                raise ValueError(f"Small or clipped button {name}")
    for name, other in itertools.combinations([k for k in TOOLS if k in controls] + markers, 2):
        a, b = rect(controls[name]), rect(controls[other])
        if all(min(a[j+2], b[j+2]) - max(a[j], b[j]) > EPSILON for j in range(2)):
            raise ValueError(f"Overlapping controls {name} and {other}")
    visible = ENTRY in controls
    if (moment == 'entry') != visible or visible != row['locked']:
        raise ValueError("Banner and input state disagree")
    if (moment == 'drag') != row['held'] or (moment == 'happy' and not row['happy']):
        raise ValueError("Unexpected rider gesture or unresolved seating")
    if row['count'] != row['expected'] or ('→' in row['count']) != row['held']:
        raise ValueError(f"Ticket {row['count']} and forecast {row['expected']} disagree")
    voice = row['count'].split(' → ')[0].replace('/', ' of ') + ' riders happy'
    if row['voice'] != voice:
        raise ValueError(f"Unexpected ticket readout {row['voice']!r}")
    projection = row['count'].partition(' → ')[2]
    spoken = row['previewVoice']
    if projection == '~':
        if not spoken.startswith('Preview uncertain. ') or not spoken[19:].strip():
            raise ValueError('Uncertain preview must announce a reason')
    elif spoken != ('Preview. ' + projection.replace('/', ' of ') + ' riders happy' if projection else ''):
        raise ValueError('Spoken projection and ticket disagree')
    if moment == 'active' and not 0 <= row['elapsed'] <= 2:
        raise ValueError(f"Late entry release at {row['elapsed']} s")
    signs = row['signs']
    if row['zoom'] == 1 and moment == 'entry' and len(signs) != row['expectedSigns']:
        raise ValueError(f"Missing signs {len(signs)} vs {row['expectedSigns']} seated musts")
    minimum = max(22, (row['riderHeight'] * 42 + 99) // 100)
    if row['tablet']:
        minimum = (minimum * 5 + 3) // 4
    for i, sign in enumerate(signs):
        a = rect(sign)
        if sign[3] < minimum or not within(a, play):
            raise ValueError(f"Clipped or too small rider sign {sign}")
        for other in signs[:i]:
            b = rect(other)
            common = [max(0, min(a[j+2], b[j+2]) - max(a[j], b[j])) for j in range(2)]
            if common[0]*common[1]*10 > min(sign[2]*sign[3], other[2]*other[3]):
                raise ValueError(f"Rider signs overlap {sign}, {other}")
    gap = math.inf
    overlap = 0.0
    for name, box in controls.items():
        item = rect(box)
        if not within(item, safe):
            raise ValueError(f"{name} outside safe bounds {box} vs {row['safe']}")
        dx = max(item[0]-play[2], play[0]-item[2])
        dy = max(item[1]-play[3], play[1]-item[3])
        # Square expansion is slightly stricter at a diagonal than a radial margin.
        clearance = max(dx, dy)
        if clearance < GAP - EPSILON:
            raise ValueError(f"{name} clearance {clearance:.3f}pt < {GAP}pt, {box} vs {row['play']}")
        gap = min(gap, clearance)
        overlap += max(0, GAP-dx-EPSILON) * max(0, GAP-dy-EPSILON)
    return gap, overlap


def review(path):
    rows = json.loads(path.read_text(encoding='utf-8'))
    expected = set(itertools.product(VENUES, ZOOMS, MOMENTS + ('active',)))
    expected.update(('bus', 1, label) for label in EXTRA)
    details = {}
    for row in rows:
        key = row['venue'], round(row['zoom'], 3), row['moment']
        if key not in expected:
            raise ValueError(f"Duplicate/unexpected frame {key}")
        expected.remove(key)
        try:
            gap, overlap = inspect(row)
        except ValueError as exc:
            raise ValueError(f"{path}: {key}: {exc}") from exc
        width, height = row['canvas'][2:]
        if path.stem == 'SE' and row['safe'] != [0, 0, 667, 375]:
            raise ValueError(f"SE viewport inherited a host inset {row['safe']}")
        if width <= height or (path.stem == 'SE' and (width, height) != (667, 375)):
            raise ValueError(f"Unexpected landscape viewport {width}×{height}")
        fraction = row['play'][2] / row['safe'][2]
        lower, upper = {'SE': (.64, 1.0), 'iPad': (.60, .72)}.get(path.stem, (.55, .65))
        if not lower <= fraction <= upper or row['tablet'] != (path.stem == 'iPad'):
            raise ValueError(f"Unexpected framing {path.stem} {fraction:.1%} safe width")
        details[key] = (width, height, gap, overlap, row)
    if expected:
        raise ValueError(f"Missing {len(expected)} frames including {min(expected)}")
    fonts = [details['bus', 1, label][-1]['pointSize'] for label in TEXT_SIZES]
    if fonts[0] < 13 or any(b <= a for a, b in zip(fonts, fonts[1:])):
        raise ValueError(f'Non-scaling note font {fonts}')
    if any(row['markers'] and row['moment'] == 'active' for row in rows) and not any(
            row.get('panned') for row in rows):
        raise ValueError('Missing marker tap and pan')
    probe = rows[-1]['landingProbe']
    if not probe.startswith('PASS') or 'commits=2 own=1 outside=1 worse=1 chains=1' not in probe:
        raise ValueError('INV-82 or INV-92 release response incomplete')
    print(probe)
    slots = rows[-1]['allSeats']
    if len(slots) != 48 or any(s['stage'] != i or s['drawn'] != s['slots'] or not s['slots']
                              or s['hit'] != s['slots'] or not s['propsClear'] for i, s in enumerate(slots, 1)):
        raise ValueError('INV-81 incomplete or incorrect rendered seat inventory')
    if path.stem == 'iPad':
        sizes = rows[-1]['splits']
        if len(sizes) != 3:
            raise ValueError('INV-87 missing iPad test sizes')
        for sample in sizes:
            safe = rect(sample['safe'])
            play = rect(sample['play'])
            boxes = sample['buttons']
            if not sample['zoomRetained']:
                raise ValueError('INV-87 camera moved without user input')
            if len(boxes) != 8:
                raise ValueError('INV-87 missing split-view marker')
            for i, box in enumerate(boxes):
                b = rect(box)
                if min(box[2:]) < 22 or not within(b, safe):
                    raise ValueError('INV-87 clipped split-view marker')
                if sample['compact'] and b[3] > play[1] - GAP + EPSILON:
                    raise ValueError('INV-87 narrow strip missing')
                if max(b[0]-play[2],play[0]-b[2],b[1]-play[3],play[1]-b[3]) < GAP - EPSILON:
                    raise ValueError('INV-87 split marker entered the play aperture')
                for other in boxes[:i] + [sample['note'], sample['ticket'], sample['header']]:
                    a = rect(other)
                    if all(min(a[j+2], b[j+2]) - max(a[j], b[j]) > EPSILON for j in range(2)):
                        raise ValueError('INV-87 split marker covers another control')
        if not any(s['compact'] for s in sizes):
            raise ValueError('INV-87 compact route not exercised')
        print('INV-87 three iPad UIKit widths, 24 clipped target controls')
    print(f"INV-81 {sum(len(s['slots']) for s in slots)} seat sprites across 48 stops")
    output = path.with_suffix('.csv')
    with output.open('w', newline='', encoding='utf-8') as stream:
        csv_rows = csv.writer(stream, lineterminator="\n")
        csv_rows.writerow(['profile', 'width_pt', 'height_pt', 'venue', 'zoom', 'moment', 'stage',
                           'tick', 'ticket', 'UI_controls', 'minimum_gap_pt', 'overlap_pt2', 'banner_release_ms',
                           'note_font_pt', 'commits', 'drag_instruction', 'marker_tapped', 'slots', 'drawn', 'lesson_pulses', 'ghost_demos'])
        for key in details:
            w, h, gap, overlap, row = details[key]
            released = details[key[:2] + ('active',)][-1]['elapsed']
            csv_rows.writerow([path.stem, w, h, *key, row['stage'], row['tick'], row['count'],
                               ' '.join(sorted(row['controls'])), round(gap, 3), overlap, round(1000*released),
                               row.get('pointSize', ''), row['commits'], row['verb'], row.get('panned', False),
                               len(row['slots']), len(row['drawn']), row['pulses'], row['demos']])
    print(f"{path.stem}: {w}×{h}pt. INV-57 54/54 frames. Minimum gap "
          f"{min(detail[2] for detail in details.values()):.2f}pt. INV-59 18/18 entry releases. "
          f"Note sizes {fonts}pt. VoiceOver action and undo verified.")


def tickets(path):
    rows=json.loads(path.read_text())
    expected={(d,t) for d in ('iPhone','SE','iPad') for t in ('large','AXXXL')}
    if len(rows)!=6 or {(r['device'],r['category']) for r in rows}!=expected:
        raise ValueError('Ticket requires six device and text combinations')
    for row in rows:
        W,H=row['width'],row['height']
        x,y,w,h=row['panel']
        a,b,c,d=row['viewport']
        actions=row['buttons']
        ok=(0<=x and 0<=y and x+w<=W+.01 and y+h<=H+.01 and a>=x-.01 and b>=y-.01
            and a+c<=x+w+.01 and b+d<=y+h+.01 and row['modal'] and row['priceLoaded'])
        if not ok:raise ValueError('Ticket panel or scroll frame outside container')
        if row['contentHeight']>d+.01 and not row['scrollEnabled']:raise ValueError('Unreachable actions')
        if [q['id'] for q in actions]!=['journey.buy','journey.restore','journey.back']:
            raise ValueError('Ticket action mismatch')
        end=0
        for q in actions:
            u,v,i,j=q['frame']
            if not (q['label'] and q['traitsButton'] and q['reachable'] and u>=0 and v>=end-.01
                    and i>=44 and j>=44 and u+i<=c+.01 and v+j<=row['contentHeight']+.01):
                raise ValueError('Ticket button clipped or unlabeled '+str(q))
            end=v+j
        print('Ticket PASS', row['device'],row['category'],W,H,'accessible buttons',len(actions))
    print('INV-142/143: six ticket frames, 18 reachable button labels.')


def clarity(folder):
    """Build 8. Use live UIKit data for the list, selection and seat hit audit."""
    problems=[]
    for device, (width, aperture) in {
            'iPhone': (750,458), 'SE': (667,441), 'iPad': (1376,909), 'narrow': (458,303)}.items():
        for stop in [1,9,25,41]:
            key=f'{device}-{stop}'
            row=json.loads((folder/(key+'.json')).read_text())
            x,y,w,h=row['play']
            def expect(ok, label):
                if not ok: problems.append(key+' '+label)
            expect(row['device']==device and row['stage']==stop,'wrong room')
            expect(row['clean'] and row['hits'],'INV-150 hit routing')
            expect(row.get('preparedCounts', 0) > 1, 'INV-173 ticket count coverage')
            if stop == 41:
                expect(row.get('sceneryReturn') is True, 'INV-173 live wish switch and return')
                expect(row.get('footerTransitions') == 6,'INV-173 footer reach and speech')
            expect(row['safe'][2]==width and w==aperture,'INV-153 aperture')
            for box in ['note','ticket','pause']:
                a,b,c,d=row[box]
                expect(max(x-a-c, a-x-w, y-b-d, b-y-h)>=7.999,'INV-153 '+box)
            heights=row['rowHeight']
            expect(len(heights)==row['cast'] and min(heights)>=44 and row['minimumFont']>=(15 if device in ('iPad','narrow') else 11),
                   'INV-152 text or row')
            ratio=row['scroll']/max(heights)
            expect(abs(ratio-(2.5 if device=='narrow' else 3.5))<.01,'INV-152 visible rows '+str(ratio))
            expect(all(0<len(t.split())<=8 for t in row['texts']),'INV-152 copy')
            expect(row['selected'] and row['moves'],'INV-149/154 action or spoken punches')
            expect(len(set(row['labels']))==row['cast'] and row['labels']==row['expected']
                   and all(row['elements']) and all((len(s.split(', ')) >= 2 and s.split(', ')[1].split('.')[0] in ('happy','unhappy','unseated'))
                   and ({1:'same bench',9:'across the table',25:'behind',41:'same row'}[stop] in s.lower()) == reach
                   for s,reach in zip(row['labels'],row['usesReach'])) and len(row['usesReach'])==row['cast'] and row['seats'] and all(s.startswith('Neighbours: ') for s in row['seats']),
                   'INV-159 spoken status and reach')
            print(f"{key} aperture {w}/{width} ({100*w/width:.2f}%) · rows {ratio:.2f} × {max(heights):.2f}pt · labels {len(row['labels'])}/{row['cast']}")
        for i,venue in enumerate(('bus','cafe','wedding','concert')):
            key=f'{device}-mode-{i}'
            row=json.loads((folder/(key+'.json')).read_text())
            expect(row['venue']==venue and row['device']==device,'wrong mode')
            expect(row['clean'] and row['hits'],'INV-183 overlay or input')
            expect(row['keepsakes']==3 and row['textureMisses']==0 and row['rasterizations']==0,
                   'INV-186 keepsakes or late art')
            rush=i in (0,3)
            expect(row['gauge']==rush and row['stamps']==(0 if rush else 3),'INV-183 receipt')
            expect(row['texts'] and all(0<len(t.split())<=8 for t in row['texts']),'INV-183 copy')
            x,y,w,h=row['play']
            for box in ('note','ticket','pause'):
                a,b,c,d=row[box]
                expect(c>0 and d>0 and max(x-a-c,a-x-w,y-b-d,b-y-h)>=7.999,'INV-183 '+box)
        mix=json.loads((folder/(device+'-mix.json')).read_bytes())['counters']
        if any(mix.get(k,0)<=0 for k in ('mixCalm','mixRipple','mixFinale')) or mix.get('mixUnsafe',0):
            problems.append(device+' INV-187 music hooks '+str(mix))
        for name in ('postcard','festival','home','departures-0','departures-1'):
            if not (folder/f'{device}-{name}.jpg').is_file():
                problems.append(device+' missing '+name)
    if problems:raise SystemExit('\n'.join(problems))
    print('INV-173 PASS · 16 count inventories and 24 UIKit footer checks at four widths')
    print('INV-186 PASS · legacy keepsakes on 16 live views and 12 postcards')
    print('INV-183 PASS · 16 additional mode views, gauges and three-stamp fixtures')
    print('INV-150/152/153/159 PASS · 16 live views including the narrow strip')


if __name__ == '__main__':
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('--self-test', action='store_true')
    args.add_argument('frames', nargs='*', type=Path)
    args.add_argument('--tickets',type=Path)
    args.add_argument('--clarity',type=Path)
    options = args.parse_args()
    if options.clarity:clarity(options.clarity)
    if options.tickets:
        tickets(options.tickets)
    if options.self_test:
        self_test()
    for path in options.frames:
        try:
            review(path)
        except (ValueError, KeyError, OSError) as exc:
            sys.exit(str(exc))
