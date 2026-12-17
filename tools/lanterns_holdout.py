#!/usr/bin/env python3
"""INV-157. Grade fixed lantern bars on a disjoint native run.

The fitter never reads this holdout. To refresh observations, run
  mkdir -p dist
  HOLDOUT_OUTPUT=dist/holdout.csv swift test -c release --filter testINV157
  python3 -B tools/lanterns_holdout.py --compare dist/holdout.csv
Use --record only for the initial capture. Never re-fit on the comparison.
"""
import argparse
from collections import Counter
import csv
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
HOLDOUT = range(1227, 1427)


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


def evaluate(raw):
    require(set(CALIBRATION).isdisjoint(HOLDOUT) and len(HOLDOUT) >= 200, 'Invalid sample split')
    sources = [json.loads(p.read_text()) for p in (ROOT / 'content/stages').glob('*/*.json')]
    stages = {s['id']: s for s in sorted(sources, key=lambda s: s['id'])}
    require(list(stages) == list(range(1, 49)), 'Missing campaign stop')
    read_pairs(SAMPLES.read_bytes(), CALIBRATION, stages)
    sample = read_pairs(raw, HOLDOUT, stages)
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
    source.add_argument('--record', type=Path, help='Archive the first independent sample')
    source.add_argument('--compare', type=Path, help='Compare a native rerun byte-for-byte')
    opts = parser.parse_args()
    verify()
    raw = (opts.record or RAW).read_bytes()
    scores = evaluate(raw)
    table = render(scores)
    daily = render(daily_census())
    if opts.record:
        require(not RAW.exists() or RAW.read_bytes() == raw, 'Do not replace a locked sample')
        RAW.write_bytes(raw)
        TABLE.write_bytes(table)
        DAILY.write_bytes(daily)
    if opts.compare:
        require(opts.compare.read_bytes() == raw, 'Native holdout differs from the published measurements')
    require(TABLE.read_bytes() == table and DAILY.read_bytes() == daily, 'Stale score table or Daily census')
    for key in ['gold_pct_B', 'silver_or_better_pct_B', 'novice_gold_pct_B']:
        values = [r[key] for r in scores]
        print(f'{key} {min(values):.1f}% to {max(values):.1f}%')
    misses = [r['stop'] for r in scores if r['within_band'] != 'yes']
    print(f'{len(scores)} stops, {len(HOLDOUT)} independent pairs each. Outside the proposed band {misses}.')
    require(not misses, f'INV-157 held-out target missed at {misses}')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, AssertionError) as error:
        raise SystemExit(f'Lantern audit failed. {error}')
