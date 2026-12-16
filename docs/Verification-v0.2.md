# Preference Seat Swarm · Build 2 verification

**December 15, 2026 · iOS prototype 0.2.0**
Base `74277f6`, delivery on [v0.2](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/v0.2). The baseline branch stays intact.

## What was tested

The room simulation and data loader run without Apple frameworks on Linux x86_64 with Swift 6.0.3. The portable workflow uses the pinned Swift 6.0.3 Jammy image. The simulator job uses Xcode 26.6 and an iPhone 17 Pro simulator with iOS 26.5 on a hosted Mac. The [release gallery](Captures/) contains actual simulator captures. The separate geometry and controller fixtures used temporary substitutes for the Apple frameworks. Those fixtures do not measure actual frame delivery or touch comfort.

| Check | Evidence excerpt | Exit |
| --- | --- | ---: |
| [P0 clean checkout](evidence/P0.md) | Reproduced the stale project, repaired CI provisioning and made the ambiguous cancellation mutation unique. 31 tests and 23 mutations. [Hosted jobs](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49688133065) | 0 after repair |
| [P1 bus](evidence/P1.log) | [4,000 sessions](evidence/P1-bus.md) with both guards. Exact v1 replay hashes retained. A subsequent runner timeout during preflight was fixed by checking the project before first boot. | 0 locally |
| [P2 stages](evidence/P2-acceptance.log) | 48 recorded stages. Both guards solved 363 timed windows each. [Hosted jobs](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49691004565) | 0 |
| [P3 story and audio](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49692469224) | 59 tests and two runs of `SEAT_QA_PASS 18600 20ec41eedc13b23c`. 13 screenshots per native build. | 0 |
| [P4 clean archive](evidence/Release.log) | `make zip`, full member checks, `make verify`, `make deep` and `make mutate` on an extracted source archive. 61 release tests including the two new regressions. | 0 |
| [Simulator from a clean archive](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49693636971) | `make ios-qa`, clean Debug and Release installs, six live checks for labels and meters in each configuration, 26 screen captures. [Recorded output](evidence/Simulator.log) | 0 |
| [Campaign](../replays/golden/campaign.json) | `make campaign` reproduced both routes, each covering 48 stages, five crossings and 80 flow events. | 0 |
| [Stage bot trials](../swarm/reports/stages.md) | `make swarm STAGES=all BOTS=500` returned `All sampled stages met the checks.` | 0 |
| [Classic stress test](../swarm/reports/nightly.md) | 5,000 18,000-tick sessions per guard. Zero unresolved searches or structural and latency failures in both configurations. | 0 |
| [Mutation log](evidence/P3-mutations.log) | 42 of 42 deliberate changes detected. No survivors, no infrastructure errors. Includes nine mutations in campaign flow. [Per-edit report](../swarm/reports/mutations.md) | 0 |
| [Blender](../production/Blender/checks.txt) | Four props reimported in both GLB and FBX. [Audio checks](../tools/audio/README.md) cover decoding, duration, loops and repeat builds. | 0 |

The hosted clean-archive run uses the same playable sources, assets, stored stages and replay recordings as this release. The final package adds the evidence, revised guide, gallery and checksum index. It also gives hosted installations more time and retries one deadline failure. The first clean archive attempt compiled Debug but the installer exceeded its 90-second deadline. The [retry check](evidence/Retry.log) reproduces a timeout and a separate non-timeout error. The ZIP digest is reported separately, avoiding a circular checksum. The entire payload can be checked after extraction with `shasum -a 256 -c SHA256SUMS`.

## The end-to-end routes

The deterministic solver spent 412,068 of 454,740 ticks in happy rooms (90.62%) and reached Lantern Night. The zero-input campaign spent zero ticks in happy rooms and still completed all 48 stages, reaching Quiet Ride Home. The default threshold is inclusive at 70%. The flow tests also cover exact equality, illegal skips, out-of-order unlocks, settings-only saves, replayed stages and corrupted snapshots. The [controller experiment](evidence/Controller.log) repeated the trip with 576 simulated drags, matched all 48 stage hashes and restored all unlocks. An idle controller run reached the second ending.

The defaults are provisional. The display title, animal cast, six stops and family story follow the brief. The game uses the original strong commit guard, systemic exterior on and story flow on. [Launcher options](../README.md#playtest-options) expose the comparison modes. [Design decisions](decisions.md) explain the paired café seating and banquet benches chosen for the paintings.

## Recovery and pacing

Each of 48 stages ran 500 complete sessions split evenly over five personas, two guard modes and 50 seeds (227–276). The two modes produced 275,230 and 403,122 checks for a better arrangement. Across 678,352 such probes there were no unresolved searches, stalls or invariant failures. All 36,300 timed minimum-swap windows reached the target. An improvement search is bounded to three exchanges. The timed room solution allows four. These are seeded observations and stage witnesses. They leave unvisited permutations open.

In the middle and late stages (3–8 at each stop), the guarded greedy bot averaged 4.86 swaps per minute and the minimum-swap bot averaged 4.99. Each met the proposed 4–12 range on 28 of 36 stages. The remaining eight per persona were slower. The early bus rooms are the main pacing risk. These rates describe bots. Human enjoyment, clarity and return play remain unmeasured.

| Venue | Solver moves, first two → last two | Median happy time, first two → last two |
| --- | ---: | ---: |
| Countryside bus | 6.5 → 12.0 | 88.98% → 79.16% |
| Harborside café | 7.0 → 15.0 | 86.75% → 76.67% |
| Movie theater | 8.0 → 13.5 | 84.09% → 79.17% |
| Garden wedding | 6.0 → 16.0 | 89.55% → 76.48% |
| Evening ferry | 7.0 → 18.5 | 86.94% → 71.13% |
| Lantern concert | 8.0 → 19.0 | 84.09% → 70.19% |

These comparisons average the two stages in each pair, using the guarded minimum-swap persona. The trend holds at all six stops. Individual rooms vary. The classic adversarial bot deliberately repeated pairs, triggering 554 guarded and 393 unguarded cycle diagnostics. Greedy had zero repeated-pair sessions in that run. The [repeated-pair seed index](evidence/Classic-repeat-seeds.csv) and the [classic report](../swarm/reports/nightly.md) separate those findings from hard failures.

## Regressions and motion choices

- **Bus and café.** The [original bus seed list](evidence/Bus-regressions.md), [café and wedding inputs](evidence/regressions/) and [early findings](evidence/P2-tuning.md) preserve the blocked view, paired-seat conflict and timing cases. The first two are also reduced to executable regressions. The ferry opener missed the greedy advantage target and was changed to a one-swap duck reunion.
- **CLI.** The [maximum-seed test](../tests/regressions/SwarmSeedBoundaryTests.swift) exercises `18446744073709551615` across both guard settings and rejects ranges that would overflow.
- **Motion and warning.** [Matched bus geometry](evidence/Exterior.md) reduced peak movement from 2.43 to 1.18 points per tick. The larger telegraph clears 24 points on all 7,200 sampled warning ticks, up from 5,100. [Two transition versions](evidence/Crossings.log) used the same seed and captures. The chosen version offers 372 clear frames out of 420, up from 285.
- **Concert and spoken controls.** The initial concert gallery showed the edge sensor covering part of the cat. The [edge check](../tests/regressions/CutoutTests.swift) now enforces the front-row reserve. An end-of-stage spoken selection once restarted stage one at tick zero. The [completion regression](../tests/regressions/FinalSeatTests.swift) and [paired controller output](evidence/Controller.log) cover that pause.
- **Performance.** The highest sampled simulation step p99 was 13.14 µs across both modes. The simulator sampled a 12-seat concert with all eight animals, ambient lights and the stage renderer. In Release, 240 frame intervals over 4.01 seconds had a median of 16.67 ms and p95 of 16.67 ms. The peak was 28.44 ms, with one interval above 25 ms. The Debug sample included a 328.15 ms outlier. This short simulator sample cannot establish sustained phone performance.

## Still open

Run [the phone playtest](Playtest.md) for tactile timing, device speaker mixing, Bluetooth routing, phone calls, sustained frame pacing, battery use, full VoiceOver speech, accessibility comfort and comprehension with the sound off. The simulator gallery samples one room per venue. The scripts cover the remaining stages through automated input. The Unity and Unreal editor helpers are untested in those engines. Tripo was not used. Blender was used for the production props. The iOS build runs natively in SpriteKit.

## Invariant audit

The [test register](invariants.md) links the individual properties. The portable run uses the release optimizer. For INV-19 and INV-30, the simulator also traverses the displayed hierarchy in each venue. For INV-25, the result covers the sampled states and the configured search bound.

| ID | Property | Automated result | Evidence |
| --- | --- | --- | --- |
| INV-01 | One occupant per cushion | Passed | [INV-01.swift](../tests/properties/INV-01.swift) |
| INV-02 | Occupant and location agree | Passed | [INV-02.swift](../tests/properties/INV-02.swift) |
| INV-03 | Every passenger accounted for | Passed | [INV-03.swift](../tests/properties/INV-03.swift) |
| INV-04 | Reserved cushions stay empty | Passed | [INV-04.swift](../tests/properties/INV-04.swift) |
| INV-05 | No pending overlap | Passed | [INV-05.swift](../tests/properties/INV-05.swift) |
| INV-06 | Exchange changes only its two seats | Passed | [INV-06.swift](../tests/properties/INV-06.swift) |
| INV-07 | Cancellation keeps the original seating | Passed | [INV-07.swift](../tests/properties/INV-07.swift) |
| INV-08 | Invalid requests cannot enter the queue | Passed | [INV-08.swift](../tests/properties/INV-08.swift) |
| INV-09 | Grace boundaries and maximum latency | Passed | [INV-09.swift](../tests/properties/INV-09.swift) |
| INV-10 | Busy input expiration and seat grace | Passed | [INV-10.swift](../tests/properties/INV-10.swift) |
| INV-11 | Only the system interrupts a commit | Passed | [INV-11.swift](../tests/properties/INV-11.swift) |
| INV-12 | Replay hash equality | Passed | [INV-12.swift](../tests/properties/INV-12.swift) |
| INV-13 | Total bounded preference scores | Passed | [INV-13.swift](../tests/properties/INV-13.swift) |
| INV-14 | Spatial locality | Passed | [INV-14.swift](../tests/properties/INV-14.swift) |
| INV-15 | Advance warning and update rate limits | Passed | [INV-15.swift](../tests/properties/INV-15.swift) |
| INV-16 | Undo restores seating and recomputes mood | Passed | [INV-16.swift](../tests/properties/INV-16.swift) |
| INV-17 | Bounded recovery on the scripted route | Passed | [INV-17.swift](../tests/properties/INV-17.swift) |
| INV-18 | Guard protects moved riders and sum | Passed | [INV-18.swift](../tests/properties/INV-18.swift) |
| INV-19 | No labels or meters in play | Source and live checks passed | [INV-19.swift](../tests/properties/INV-19.swift) |
| INV-20 | Graph capacity, topology and side tags match the seating | Passed | [INV-20.swift](../tests/properties/INV-20.swift) |
| INV-21 | Scenery timeline and hash are deterministic | Passed | [INV-21.swift](../tests/properties/INV-21.swift) |
| INV-22 | Systemic view follows visibility or ignores it with the flag off | Passed | [INV-22.swift](../tests/properties/INV-22.swift) |
| INV-23 | Malformed stage data produces typed failures | Passed | [INV-23.swift](../tests/properties/INV-23.swift) |
| INV-24 | Both guards have timed solutions at every scripted interval | Passed | [INV-24.swift](../tests/properties/INV-24.swift) |
| INV-25 | Reachable unhappy samples have bounded improvements | Sample passed | [INV-25.swift](../tests/properties/INV-25.swift) |
| INV-26 | Ordered unlocks and monotone completed prefix | Passed | [INV-26.swift](../tests/properties/INV-26.swift) |
| INV-27 | Legal flow edges, all screens reachable and equivalent skips | Passed | [INV-27.swift](../tests/properties/INV-27.swift) |
| INV-28 | Save round trips and safe rejection of corrupt or future files | Passed | [INV-28.swift](../tests/properties/INV-28.swift) |
| INV-29 | Deterministic ending based on weighted happy ticks | Passed | [INV-29.swift](../tests/properties/INV-29.swift) |
| INV-30 | No text or meters during play across all venues | Six live checks per build passed | [INV-30.swift](../tests/properties/INV-30.swift) |
| INV-31 | The original bus traces preserve every v1 hash | Passed | [INV-31.swift](../tests/properties/INV-31.swift) |
| INV-32 | VIEW changes give at least 144 ticks of warning | Passed | [INV-32.swift](../tests/properties/INV-32.swift) |

## Stage results

The [full swarm tables](../swarm/reports/stages.md) report both guard modes, all five personas, recovery, friction, step CPU time, solver windows and detected blocks. The table below uses the default guard. G is the greedy bot, M the minimum-swap bot. Happiness is median happy time. Recovery, swaps per minute and friction are for G. Moves lists the solver’s legal exchanges in each successive window. The links open the exact recorded input witness. Every window was also solved with the guard disabled.

| Stage | Venue | G % | M % | Recovery | Swaps/min | Friction | Blocked | Moves |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| [1. A Place Together](../replays/golden/stages/01.json) | bus | 88.26 | 87.96 | 2.33 s | 2.40 | 0.00% | 0 | 1 2 1 1 1 1 |
| [2. The Orchard Road](../replays/golden/stages/02.json) | bus | 89.63 | 90.00 | 2.56 s | 2.50 | 0.00% | 0 | 1 1 1 1 1 1 |
| [3. Sun on the River](../replays/golden/stages/03.json) | bus | 87.55 | 87.34 | 2.52 s | 2.98 | 0.00% | 0 | 2 1 1 1 1 1 1 |
| [4. Sparrow Crossing](../replays/golden/stages/04.json) | bus | 50.50 | 72.94 | 2.57 s | 2.73 | 0.00% | 0 | 1 3 2 2 2 2 2 |
| [5. The Old Mill](../replays/golden/stages/05.json) | bus | 79.17 | 77.56 | 5.28 s | 4.29 | 0.00% | 0 | 3 2 2 0 0 2 2 |
| [6. Wildflower Lane](../replays/golden/stages/06.json) | bus | 54.08 | 85.02 | 2.00 s | 2.86 | 0.00% | 0 | 3 2 1 0 0 1 1 1 |
| [7. Through the Bluff](../replays/golden/stages/07.json) | bus | 66.91 | 73.68 | 2.65 s | 3.75 | 0.00% | 0 | 3 3 2 0 0 2 2 2 |
| [8. Last Stop by the Sea](../replays/golden/stages/08.json) | bus | 41.79 | 84.64 | 0.70 s | 2.33 | 0.00% | 0 | 3 2 1 0 0 1 1 1 1 |
| [9. The Window Table](../replays/golden/stages/09.json) | cafe | 87.66 | 87.32 | 2.52 s | 2.92 | 0.00% | 0 | 2 1 1 1 1 1 |
| [10. Two for Tea](../replays/golden/stages/10.json) | cafe | 85.85 | 86.17 | 2.66 s | 3.18 | 0.00% | 0 | 2 1 1 1 1 1 |
| [11. The Open Door](../replays/golden/stages/11.json) | cafe | 73.27 | 71.48 | 5.72 s | 6.12 | 0.00% | 0 | 2 2 2 2 2 2 2 |
| [12. Apricot Jam](../replays/golden/stages/12.json) | cafe | 80.38 | 79.92 | 2.81 s | 4.29 | 0.00% | 0 | 2 2 2 1 1 1 1 |
| [13. Waiting for Croissants](../replays/golden/stages/13.json) | cafe | 80.45 | 79.79 | 4.52 s | 4.12 | 0.00% | 0 | 2 1 2 0 0 2 2 2 |
| [14. The Tea Tray](../replays/golden/stages/14.json) | cafe | 78.76 | 79.82 | 3.22 s | 4.12 | 0.00% | 0 | 1 1 3 0 0 2 2 2 |
| [15. A Table for Friends](../replays/golden/stages/15.json) | cafe | 77.56 | 75.44 | 5.18 s | 5.33 | 0.00% | 0 | 3 1 2 1 0 2 2 2 2 |
| [16. The Matinee Bell](../replays/golden/stages/16.json) | cafe | 79.95 | 77.91 | 4.45 s | 4.80 | 0.00% | 0 | 2 1 2 0 0 2 2 2 2 2 |
| [17. The Matinee](../replays/golden/stages/17.json) | theater | 45.79 | 87.32 | 0.00 s | 0.83 | 0.00% | 0 | 2 1 1 1 1 1 |
| [18. Velvet Aisles](../replays/golden/stages/18.json) | theater | 76.06 | 80.86 | 5.40 s | 5.00 | 0.00% | 0 | 2 1 1 1 2 2 |
| [19. The Tallest Ears](../replays/golden/stages/19.json) | theater | 75.20 | 86.27 | 2.92 s | 3.67 | 0.00% | 0 | 1 1 2 1 1 1 1 |
| [20. Shadows on the Screen](../replays/golden/stages/20.json) | theater | 71.67 | 72.83 | 5.77 s | 5.57 | 0.00% | 0 | 2 1 2 2 2 2 2 |
| [21. The Overture](../replays/golden/stages/21.json) | theater | 42.69 | 77.29 | 3.10 s | 2.62 | 0.00% | 0 | 2 1 3 0 0 2 2 2 |
| [22. Thunder in the Hills](../replays/golden/stages/22.json) | theater | 79.56 | 83.97 | 5.18 s | 4.12 | 0.00% | 0 | 1 2 2 0 0 2 1 1 |
| [23. The Late Show](../replays/golden/stages/23.json) | theater | 70.93 | 76.85 | 3.37 s | 4.50 | 0.00% | 0 | 3 1 2 0 0 2 2 2 2 |
| [24. After the Credits](../replays/golden/stages/24.json) | theater | 80.47 | 81.50 | 3.08 s | 4.20 | 0.00% | 0 | 3 2 2 0 0 2 1 1 1 1 |
| [25. The Garden Gate](../replays/golden/stages/25.json) | wedding | 89.63 | 90.00 | 2.56 s | 2.50 | 0.00% | 0 | 1 1 1 1 1 1 |
| [26. Plus One](../replays/golden/stages/26.json) | wedding | 84.81 | 89.09 | 2.67 s | 3.64 | 0.00% | 0 | 1 1 1 1 1 1 |
| [27. Under the Wisteria](../replays/golden/stages/27.json) | wedding | 70.90 | 74.13 | 5.97 s | 6.12 | 0.00% | 0 | 2 1 2 2 2 2 2 |
| [28. A Dance for Two](../replays/golden/stages/28.json) | wedding | 68.49 | 68.03 | 6.05 s | 6.43 | 0.00% | 0 | 3 2 2 2 2 2 2 |
| [29. To the Happy Pair](../replays/golden/stages/29.json) | wedding | 68.68 | 70.01 | 5.68 s | 6.00 | 0.00% | 0 | 2 2 2 2 2 2 2 2 |
| [30. The Second Toast](../replays/golden/stages/30.json) | wedding | 71.38 | 68.44 | 3.38 s | 4.50 | 0.00% | 0 | 3 1 2 2 3 2 2 2 |
| [31. Gather Round](../replays/golden/stages/31.json) | wedding | 63.96 | 84.19 | 5.61 s | 6.00 | 0.00% | 0 | 3 1 1 1 1 1 1 1 1 |
| [32. One Last Waltz](../replays/golden/stages/32.json) | wedding | 62.91 | 68.77 | 5.99 s | 5.70 | 0.00% | 0 | 3 2 2 2 2 2 2 2 2 2 |
| [33. All Aboard](../replays/golden/stages/33.json) | ferry | 87.66 | 90.00 | 2.52 s | 2.92 | 0.00% | 0 | 1 1 1 1 1 1 |
| [34. The Lighthouse](../replays/golden/stages/34.json) | ferry | 73.60 | 83.89 | 2.62 s | 2.73 | 0.00% | 0 | 1 1 1 1 2 2 |
| [35. Facing the Breeze](../replays/golden/stages/35.json) | ferry | 73.97 | 74.13 | 5.93 s | 5.31 | 0.00% | 0 | 2 1 2 2 2 2 2 |
| [36. Across the Aisle](../replays/golden/stages/36.json) | ferry | 69.93 | 70.05 | 5.96 s | 6.00 | 0.00% | 0 | 2 2 2 2 2 2 2 |
| [37. A Little Spray](../replays/golden/stages/37.json) | ferry | 72.53 | 74.92 | 5.75 s | 6.00 | 0.00% | 0 | 1 1 2 2 2 2 2 2 |
| [38. The Windward Rail](../replays/golden/stages/38.json) | ferry | 72.31 | 70.01 | 5.78 s | 6.00 | 0.00% | 0 | 2 2 2 2 2 2 2 2 |
| [39. Blue Hour](../replays/golden/stages/39.json) | ferry | 70.52 | 70.05 | 5.90 s | 6.33 | 0.00% | 0 | 2 2 2 2 2 2 2 2 2 |
| [40. First Light on the Pier](../replays/golden/stages/40.json) | ferry | 70.62 | 72.22 | 5.92 s | 6.00 | 0.00% | 0 | 2 1 2 2 2 2 2 2 2 2 |
| [41. The Harbor Stage](../replays/golden/stages/41.json) | concert | 45.79 | 87.32 | 0.00 s | 0.83 | 0.00% | 0 | 2 1 1 1 1 1 |
| [42. Moonlit Seats](../replays/golden/stages/42.json) | concert | 81.28 | 80.86 | 3.27 s | 4.09 | 0.00% | 0 | 2 1 1 1 2 2 |
| [43. Behind the Pillars](../replays/golden/stages/43.json) | concert | 70.33 | 86.14 | 5.91 s | 5.71 | 0.00% | 0 | 2 1 1 1 1 1 1 |
| [44. A Sliver of Light](../replays/golden/stages/44.json) | concert | 71.51 | 72.55 | 3.38 s | 4.71 | 0.00% | 0 | 1 2 2 2 2 2 2 |
| [45. The Sound Check](../replays/golden/stages/45.json) | concert | 67.50 | 68.27 | 6.01 s | 6.38 | 0.00% | 0 | 3 2 2 2 2 2 2 2 |
| [46. Starry Chorus](../replays/golden/stages/46.json) | concert | 65.38 | 68.51 | 5.97 s | 6.38 | 0.00% | 0 | 2 3 2 2 2 2 2 2 |
| [47. The First Firework](../replays/golden/stages/47.json) | concert | 45.68 | 70.26 | 3.17 s | 3.67 | 0.00% | 0 | 3 1 2 2 2 2 2 2 2 |
| [48. The Lantern Festival](../replays/golden/stages/48.json) | concert | 67.57 | 70.11 | 5.77 s | 5.40 | 0.00% | 0 | 2 1 3 2 2 2 2 2 2 2 |
