#!/usr/bin/env python3
"""INV-157, INV-167, INV-168. Grade fixed lantern bars on a disjoint native run.

The fitter never reads this holdout. To refresh observations, run
  mkdir -p dist
  HOLDOUT_OUTPUT=dist/holdout.csv swift test -c release --filter testINV157
  python3 -B tools/lanterns_holdout.py --compare dist/holdout.csv
Use --record to archive the fixed expansion. Never re-fit on the comparison.
"""
import argparse
from collections import Counter
import csv
import gzip
import hashlib
import io
import json
from pathlib import Path
import re
import statistics

from build_lanterns import ROOT, SAMPLES, verify

EVIDENCE = ROOT / 'docs/evidence/build8'
RAW = EVIDENCE / 'lantern-seeds-B.csv'
TABLE = EVIDENCE / 'lantern-holdout.csv'
DAILY = EVIDENCE / 'daily-year.csv'
CALIBRATION = range(227, 427)
INITIAL = range(1227, 1427)
HOLDOUT = range(1227, 3227)
FULL = EVIDENCE / 'lantern-seeds-B.csv.gz'
FIRST_TABLE = EVIDENCE / 'lantern-holdout-initial.csv'
FIT_SHA = 'a639f249d2c8fae57b11596ca6052a1f5843d7c6d23935c72a69b53d800dc18c'
FIRST_SHA = 'f2c006be6f01f460381f89f9e289dc72809d913992676e0b6a9f688b936094f9'
FULL_SHA = '9617abba434281fab7f07c6ab6d8477f649974870934008f423565995a6e46b2'


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read_pairs(raw, seeds, stages):
    reader = csv.DictReader(io.StringIO(raw.decode('utf-8')))
    require(reader.fieldnames == ['stop', 'seed', 'human', 'novice', 'misses', 'attempts', 'undos'],
            'Unexpected trial columns')
    by_stop = {s: [] for s in stages}
    for stop, stage in stages.items():
        for seed in seeds:
            record = next(reader, None)
            require(record is not None, f'Missing trial at stop {stop}, seed {seed}')
            row = {key: int(v) for key, v in record.items()}
            require((row['stop'], row['seed']) == (stop, seed),
                    f'Wrong or repeated trial at stop {stop}, seed {seed}')
            require(0 <= row['undos'] <= row['misses'] <= row['attempts'], f'Invalid moves at {stop}')
            for name in ['human', 'novice']:
                require(row[name] == -1 or 0 < row[name] <= stage['duration'],
                        f'Invalid {name} time at {stop}, seed {seed}')
            by_stop[stop].append(row)
    require(next(reader, None) is None, 'Trailing trials')
    return by_stop


def render(rows):
    buf = io.StringIO()
    writer = csv.DictWriter(buf, fieldnames=list(rows[0]), lineterminator='\n')
    writer.writeheader()
    writer.writerows(rows)
    return buf.getvalue().encode('utf-8')


def daily_census():
    generator = (ROOT / 'stageio/DailySeat.swift').read_text()
    require('let deal = deck[date % deck.count]' in generator and 'deck = DailyDeal.cards' in generator,
            'Re-audit venue selection before reporting this deck')
    cards = (ROOT / 'stageio/DailyDeck.swift').read_text()
    deck = re.findall(r'DailyDeal\(\s*\.(\w+),\s*\.(\w+),', cards)
    require(len(deck) > 0 and len(deck) == cards.count('DailyDeal('), 'Unreadable Daily cards')
    all_cards = Counter(venue for _, venue in deck)
    require(len(all_cards) == 6, 'Expected six Daily venues')
    def tally(days):
        return Counter(deck[d % len(deck)][1] for d in range(days))
    year, long_run = tally(365), tally(3650)
    return [dict(venue=v, deck_cards=all_cards[v], seeds_0_to_364=year[v], seeds_0_to_3649=long_run[v])
            for v in sorted(all_cards)]


def frozen_declarations():
    # Read the same typed pre-change declarations as StageCatalog. These
    # boundaries can never qualify a stage for a holdout exception.
    code = (ROOT / 'stageio/FrozenLanterns.swift').read_text()
    records = re.findall(r'0x([0-9a-f]+):\s*\.event\(tick: (\d+)\)', code)
    parsed = {int(key, 16): int(tick) for key, tick in records}
    require(len(parsed) == len(records) == 2, 'Unexpected frozen declarations')
    return parsed


def schedule(stage, frozen=None):
    stop = stage['id']
    bar = stage['lanterns']['bar']
    limits = [bar[key]['ticks'] for key in ('gold', 'silver')]
    changes = {item['at'] for item in stage['events'] + stage['timeline']}
    nearby = {tick for tick in changes if any(abs(limit - tick) <= 1 for limit in limits)}
    if frozen is not None:
        require('gate' not in bar and nearby == {frozen} and limits[0] == frozen,
                f'Invalid pre-change boundary at stop {stop}')
        return None
    if 'gate' not in bar:
        require(not nearby, f'Undeclared threshold at stop {stop}')
        return None
    gate = bar['gate']
    require(type(gate) is dict and set(gate) == {'event'}, f'Invalid gate at stop {stop}')
    event = gate['event']
    require(type(event) is dict and set(event) == {'tick'} and type(event['tick']) is int,
            f'Invalid event at stop {stop}')
    tick = event['tick']
    require(nearby == {tick}, f'Missing, mismatched or redundant event at stop {stop}')
    return tick


def audit(scores, raw):
    declarations = frozen_declarations()
    stages = {}
    gates = {}
    for path in (ROOT / 'content/stages').glob('*/*.json'):
        source = path.read_bytes()
        stage = json.loads(source)
        stop = stage['id']
        fingerprint = 14695981039346656037
        for byte in source:
            fingerprint = ((fingerprint ^ byte) * 1099511628211) & 0xffffffffffffffff
        frozen = declarations.pop(fingerprint, None)
        tick = schedule(stage, frozen)
        if tick is not None:
            gates[stop] = tick
        stages[stop] = stage
    require(not declarations, 'Missing frozen pre-change sources')
    require(gates == {9: 1200}, 'D73 requires exactly the declared street opening')
    sample = read_pairs(raw, HOLDOUT, dict(sorted(stages.items())))
    exceptions = {}
    for row in scores:
        stop = row['stop']
        require(row['silver_or_better_pct_B'] >= 85, f'Silver target missed at {stop}')
        if row['within_band'] == 'yes':
            continue
        tick = gates.get(stop)
        require(tick is not None and row['gold_ticks'] == tick + 1,
                f'INV-157 unaccounted gold miss at {stop}')
        # When the room becomes happy in its wait loop, LanternPersona
        # advances once before recording the result. Live RideRules can
        # already observe happiness on the scripted tick (INV-167).
        trials = sample[stop]
        tied = sum(r['human'] == tick + 1 for r in trials)
        require(4 * tied >= len(trials), f'Ties below 25% at {stop}')
        exceptions[stop] = tick
        print(f"Stop {stop}: gold {row['gold_pct_B']:.2f}%, silver+ {row['silver_or_better_pct_B']:.2f}%, "
              f"event {tick}, {tied}/{len(trials)} first happy on {tick + 1}.")
    require(exceptions == gates, 'Every declared holdout exception must be necessary')
    print('Verified event evidence and all 48 schedules. Daily cards checked by Swift.')


def evaluate(raw, panel):
    require(set(CALIBRATION).isdisjoint(panel) and len(panel) >= 200, 'Invalid sample split')
    sources = [json.loads(p.read_text()) for p in (ROOT / 'content/stages').glob('*/*.json')]
    stages = {s['id']: s for s in sorted(sources, key=lambda s: s['id'])}
    require(list(stages) == list(range(1, 49)), 'Missing campaign stop')
    read_pairs(SAMPLES.read_bytes(), CALIBRATION, stages)
    sample = read_pairs(raw, panel, stages)
    prefix = render([r for pairs in sample.values() for r in pairs[:len(INITIAL)]])
    require(prefix == RAW.read_bytes(), 'First 200 trials differ from the parent build')
    fits = list(csv.DictReader((EVIDENCE / 'lantern-fit.csv').read_text().splitlines()))
    scores = []
    for stop, stage in stages.items():
        fit = fits[stop - 1]
        require(int(fit['stop']) == stop, f'Fit row mismatch at {stop}')
        bar = stage['lanterns']['bar']
        gold, silver = (bar[x]['ticks'] for x in ('gold', 'silver'))
        trials = sample[stop]
        def rate(kind, limit):
            return 100 * sum(0 < r[kind] <= limit for r in trials) / len(trials)
        def median(kind):
            return statistics.median(r[kind] if r[kind] > 0 else stage['duration'] for r in trials)
        gg, sg = rate('human', gold), rate('human', silver)
        scores.append(dict(
            stop=stop, venue=stage['venue'], title=stage['title'], par=stage['lanterns']['moves'],
            pairs_B=len(trials), gold_ticks=gold, silver_ticks=silver,
            gold_pct_B=gg, silver_or_better_pct_B=sg, novice_gold_pct_B=rate('novice', gold),
            novice_silver_or_better_pct_B=rate('novice', silver),
            competent_median_ticks_B=median('human'), novice_median_ticks_B=median('novice'),
            old_gold_pct_B=rate('human', int(fit['before_gold_ticks'])),
            old_silver_or_better_pct_B=rate('human', int(fit['before_silver_ticks'])),
            gold_minus_one_tick_pct_B=rate('human', gold - 1),
            gold_plus_one_tick_pct_B=rate('human', gold + 1),
            within_band='yes' if 35 <= gg <= 75 and sg >= 85 else 'no'))
    return scores


def main():
    parser = argparse.ArgumentParser()
    source = parser.add_mutually_exclusive_group()
    source.add_argument('--record', type=Path, help='Archive the fixed expansion')
    source.add_argument('--compare', type=Path, help='Compare a native rerun byte-for-byte')
    parser.add_argument('--check-evidence', action='store_true',
                        help='Verify observation integrity only. Report all band misses without grading them.')
    opts = parser.parse_args()
    verify()
    fit = EVIDENCE / 'lantern-fit.csv'
    require(hashlib.sha256(fit.read_bytes()).hexdigest() == FIT_SHA,
            'Set A fit changed after seeing the validation data')
    require(hashlib.sha256(RAW.read_bytes()).hexdigest() == FIRST_SHA, 'First validation panel changed')
    first = evaluate(RAW.read_bytes(), INITIAL)
    require(FIRST_TABLE.read_bytes() == render(first), 'Incorrect initial scorecard')
    require([r['stop'] for r in first if r['within_band'] != 'yes'] == [9],
            'Original stop 9 miss must remain documented')
    require(DAILY.read_bytes() == render(daily_census()), 'Stale Daily census')
    if opts.record:
        raw = opts.record.read_bytes()
        require(hashlib.sha256(raw).hexdigest() == FULL_SHA, 'Native observations differ from locked expansion')
        scores = evaluate(raw, HOLDOUT)
        if FULL.exists():
            require(gzip.decompress(FULL.read_bytes()) == raw, 'Do not replace a locked sample')
        else:
            with FULL.open('wb') as f:
                with gzip.GzipFile(fileobj=f, filename='', mode='wb', mtime=0) as dst:
                    dst.write(raw)
        TABLE.write_bytes(render(scores))
    panel = HOLDOUT if FULL.exists() else INITIAL
    raw = gzip.decompress(FULL.read_bytes()) if FULL.exists() else RAW.read_bytes()
    if FULL.exists():
        require(hashlib.sha256(raw).hexdigest() == FULL_SHA, 'Expanded observations changed')
    scores = evaluate(raw, panel)
    if opts.compare:
        require(opts.compare.read_bytes() == raw, 'Native holdout differs from the published measurements')
    require(TABLE.read_bytes() == render(scores), 'Stale score table')
    print('Initial 200 pairs per stop. Stop 9 crossed the upper target at 77.0%.')
    for key in ['gold_pct_B', 'silver_or_better_pct_B', 'novice_gold_pct_B']:
        values = [r[key] for r in scores]
        print(f'{key} {min(values):.2f}% to {max(values):.2f}%')
    misses = [r['stop'] for r in scores if r['within_band'] != 'yes']
    print(f'{len(scores)} stops, {len(panel)} held-out pairs each. Outside the proposed band {misses}.')
    if opts.check_evidence:
        print('Verified sample and report integrity only. The strict target is graded separately.')
        return
    require(panel == HOLDOUT, 'Missing extended holdout')
    audit(scores, raw)


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, AssertionError) as error:
        raise SystemExit(f'Lantern audit failed. {error}')
