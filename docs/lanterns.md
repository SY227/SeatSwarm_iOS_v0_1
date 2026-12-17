# Build 6 · How a stop earns its lanterns

**D27 keeps candidate C.** Finishing a stop earns bronze. The first time every seated rider is happy determines whether the award rises to silver or gold. A later scenery change cannot take that moment away. Undo restores the earlier clock and record. A saved ride reconstructs the first solved tick from its commands. A replay can improve the saved award but cannot lower it.

## Build 8 thresholds

Use the [current scorecard](evidence/build8/lantern-holdout.csv) and [calibration notes](evidence/build8/lantern-method.md) for current thresholds. At The Orchard Road, gold still ends at tick 856. Silver now ends at tick 1,666. Moves describe how the rider reached the result. They have no weight when a first-happy tick is available.

## Historical comparison through Build 7

The following observations, tuning procedure and example thresholds describe the earlier build.

## S-G · The Orchard Road

Stop 2 now allows a minute. A family that makes its first right move at 15 seconds, solves the board at 20 seconds and stays settled for five seconds earns silver. The [regression recording](../replays/seeds/stop-2-human.json) reproduces that case. Gold takes at most 856 simulation ticks (14.27 seconds) and silver takes at most 1,352 ticks (22.53 seconds). The thresholds include their last tick.

The [Swift comparison](../tests/properties/INV-84.swift) replayed the same 200 seeds per pace on this static room. Counts are **bronze / silver / gold**, with exactly one award per run. The archived comparison is in [job 153840121284](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49915544632/job/153840121284). These two comparison tests passed in that development run. The overall job still had outstanding integration checks.

| Candidate | Human-speed bot | Novice bot | Interpretation |
| --- | ---: | ---: | --- |
| A · lengthen cap by half, retain percentage thresholds | 200 / 0 / 0 | 200 / 0 / 0 | The room ends five seconds after the solve. A longer cap gives no extra time to build the percentage once settled. |
| B · gold on a first solve within par plus two | 0 / 0 / 200 | 0 / 0 / 200 | Every run got gold, leaving no room to improve this lesson. |
| C · first-solve time bands | 20 / 80 / 100 | 0 / 0 / 200 | A slower first attempt can earn silver while a practiced player can still improve the result. |

Only C remains in the live app. The earlier aggregate result format without a first-solve observation retains its own percentage calculation for compatibility. The simulator comparison, including its temporary branch identifiers, is reported separately in [verification](Verification-v0.6.md).

## Where the numbers come from

The [native persona](../swarm/Personas/LanternPersona.swift) reads unmet signs, tests the count in a projected seat and consults the hint search if no single visible exchange improves it. Human-speed decisions take 5–8 seconds, with a 20% chance of an unintended seat. The novice profile takes 1.5–3 seconds at 15%. A mistaken exchange that worsens the board or fails to improve the score is undone through the same history mechanism as in play. The time spent deciding stays on the clock. Each profile uses paired seeds 227–426 at every stop so the same sequence of reaction times and errors is available for comparison.

The [9,600 paired observations](../swarm/reports/lantern-samples.csv) use one row per stop and seed. The timers measure the first all-happy state, so the budget trials stop at that event or at the cap. The campaign totals sum those awards across 48 stops with no replay bonus. The separate campaign swarm exercises the complete duration and all disruptions.

- Human-speed bots missed 8,733 of 42,840 intended targets and used undo 6,709 times. The lowest silver-or-better rate was 180/200. Minimum gold was 100/200 on the bus and 70/200 across the other venues.
- The lowest novice gold rate was 197/200. Human-speed runs reached 100 of 144 lanterns in 134/200 campaigns. The median was 105 lanterns.
- These are calibration results on the same seeds used to derive the bars. They cannot establish how five new players will behave. Compare [H1](Playtest.md) with the opening times and re-evaluate the decision delay and error rate.

Use the larger of the human median on the bus (35th percentile elsewhere) and the novice 98th percentile for gold, capped one tick before the deadline. Silver uses the human 90th percentile with a minimum of 20 seconds and one tick beyond gold. Both measurements use the simulation clock so Relax preserves identical awards for identical input ticks.

The pacing check keeps INV-52 at 47 timed rooms. The second lesson has no intervening wave. Its full-cap rate is two moves per minute, but its minimum-move bot solves it in about 6.06 seconds and settles for five, giving about 10.85 moves per active minute. The other 46 timed rooms retain their full-cap calculation. The first tutorial remains exempt.

## Reproduce

From the project root, run the following for a strict check.

```sh
PERSONA_SEEDS=200 swift test -c release --filter LanternPersonaTests
python3 tools/build_lanterns.py
python3 tools/check_curve.py
```

After an intentional rules or layout change, rebuild the observations and author the new bands.

```sh
GENERATE_BARS=1 PERSONA_SEEDS=200 swift test -c release --filter LanternPersonaTests
python3 tools/build_lanterns.py --write
python3 tools/build_lanterns.py
```

The L7 script independently derives the thresholds from the ordered rows and compares each SHA-256 source field against the data, stage mechanics and resulting bands. Deep CI repeats the Swift trials and compares all rows. The CLI `swift run -c release SeatSwarm --personas` writes fresh observations and returns failure when the installed bands disagree.

## Build 9 · The Window Table

The street opens at tick 1,200. A room that is already happy or settles by tick 1,201 earns gold. The result calls out the street opening so the player can recognize the moment without watching a timer.

In the held-out set, 352 of 2,000 simulated runs were happy by tick 1,200. Another 1,151 were first recorded at 1,201 because the benchmark advances after waiting. That moves the reported gold rate from 17.60% to 75.15% in one tick. The decoder checks that the named event exists and that the threshold is adjacent. The holdout validator requires the tie mass and enforces the original silver floor. It still prints the raw percentages.

The theater and ferry inputs at stops 17 and 37 have thresholds exactly on a change. They retain their original JSON. A typed declaration is bound to each file’s exact bytes, with independent SHA-256 checks. Neither receives a statistical exception.
