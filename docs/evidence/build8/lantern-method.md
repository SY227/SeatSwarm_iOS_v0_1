# Build 8 lantern audit

## Fit once, grade separately

The [existing 9,600 native pairs](../../../swarm/reports/lantern-samples.csv) are set A, seeds 227–426 at each of 48 stops. The [fit sheet](lantern-fit.csv) is derived exclusively from A. Each original stage source identifier is checked against the original mechanics, paired observations and Build 7 bar. For Build 8, the final column in the fit sheet binds those same inputs to the new bar with SHA-256. Only the tick fields inside the stage’s lantern bar can change. The [Python calibration](../../../tools/build_lanterns.py) and [native survey](../../../swarm/Personas/LanternPersona.swift) independently implement the same fit.

- Gold uses the competent median, choosing the side of a shared first-happy tick closest to a 50% award rate. The original 98th percentile safeguard for the fast profile and the end-of-ride cap remain.
- Silver uses the competent 95th percentile to leave headroom for the proposed 85% held-out floor. It stays at least 20 seconds and one tick beyond gold, subject to the ride limit.
- Equal first-happy times get equal awards. The scorer has no move-count tie breaker. At stop 9, 29 of 200 calibration trials finish before tick 1,201 and 147 finish by that tick. That jump from 14.5% to 73.5% leaves no intermediate attainable rate with one inclusive threshold.

The [native holdout](../../../tests/properties/INV-157.swift) runs the same two profiles on set B. The fixed expansion includes trials 1,227–3,226, with the original seeds 1,227–1,426 retained in full. Each pair uses one shared seed, separate rooms and the existing first-happy stop rule. [Raw B](lantern-seeds-B.csv.gz) stores first-happy ticks, with −1 for no solve. [Per-stop results](lantern-holdout.csv) grade both clocks on those same observations. Silver-or-better includes gold. Adjacent tick rates expose bunched outcomes. A missed target stays visible. Never move a threshold after consulting B.

## Why novice gold is so high

The profile called novice is actually the faster and more accurate of the two. The native persona gives that profile 90–180 ticks per decision and a 15% chance of a mistaken target. The competent profile gets 300–480 ticks and a 20% error chance. Both use the same choice search, fallback hint solver and undo recovery. The gold calibration also protects the fast profile’s 98th percentile. Those choices make high novice gold expected. The score cannot establish that a human beginner would earn gold. Keep this profile for INV-84 comparisons and use the device pass to assess actual beginner comprehension.

## Daily Seat

The [annual census](daily-year.csv) follows the generator’s date modulo the [compiled 72-card deck](../../../stageio/DailyDeck.swift). It includes 24 ferry cards and three wedding cards. Over seeds 0–364 the ferry appears 121 times and the wedding 16 times. Extending to 3,650 dates reproduces the earlier 1,215 and 153. The skew follows the authored deck. There is no evidence of a selection bug. No venue weights or authored deals changed.

## Reproduce at the repository root

```sh
python3 -B tools/build_lanterns.py
swift test -c release --filter testINV156
mkdir -p dist
HOLDOUT_OUTPUT=dist/holdout.csv swift test -c release --filter testINV157
python3 -B tools/lanterns_holdout.py --check-evidence --compare dist/holdout.csv
python3 -B tools/lanterns_holdout.py --compare dist/holdout.csv
```

The evidence-only command checks sample hashes, the retained initial observations, native reproduction and the generated report. It prints the missed stop. The final command grades the strict target and must exit nonzero for any miss.

## Initial observation and one fixed expansion

The [first run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50102126459/job/154476230262) measured the [first 200 pairs per stop](lantern-seeds-B.csv) on the parent build. Their SHA-256 is `f2c006be6f01f460381f89f9e289dc72809d913992676e0b6a9f688b936094f9`. The [corresponding Build 8 run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50103159080/job/154479862753) returned byte-identical raw observations and replayed the campaign solver through 504 committed drops across all 48 rooms. The [initial scorecard](lantern-holdout-initial.csv) records one miss. Stop 9 had 154/200 gold, or 77%, above the proposed 75% ceiling. A cutoff one tick earlier drops to 43/200, or 21.5%. The crowded tick follows the first [street and construction change](../../../content/stages/cafe/09.json). The other 47 stops ranged from 43% to 56.5%. Every stop reached at least 92% silver or better.

To quantify uncertainty at this discontinuity, the single fixed expansion uses seeds 1,227–3,226, or 2,000 pairs at **every** stop. The first 200 trials remain included and must match the parent run. The calibration sheet was frozen before grading the first 200 and retains SHA-256 `a639f249d2c8fae57b11596ca6052a1f5843d7c6d23935c72a69b53d800dc18c`. No threshold, persona or seed selection changes are allowed after this expansion.

## Fixed expansion result

The [expanded native run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50104021443/job/154482918837) returned 96,000 pairs. The [compressed raw observations](lantern-seeds-B.csv.gz) have SHA-256 `9617abba434281fab7f07c6ab6d8477f649974870934008f423565995a6e46b2` after decompression. All 9,600 observations in the first sample match byte for byte.

| Reading | [Measured on the expanded sample](lantern-holdout.csv) |
| --- | --- |
| Competent gold | 42.00% at stop 24 through 75.15% at stop 9 |
| Competent silver or better | 92.40% at stop 45 through 97.80% at stop 1 |
| Fast profile, called novice in code | 99.05% through 100% gold |
| Proposed band | 47 of 48 stops inside. Stop 9 is 0.15 percentage points above the upper bound. |

**The Window Table, stop 9.** A cutoff of 1,200 ticks produces 352 gold results in 2,000 trials, or 17.60%. A cutoff of 1,201 ticks produces 1,503, or 75.15%. The 1,151 equal-time outcomes are inseparable under an inclusive time award. No integer threshold can satisfy 35–75% for this stop. The original gold threshold stands. Simon can decide whether to accept the three observations over the proposed ceiling. The strict comparison reports this miss.
