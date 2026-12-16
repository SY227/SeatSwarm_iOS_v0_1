# Build 5 · Smooth, Honest & Seen

iOS 0.5.0 · December 16, 2026 · [Branch v0.5](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/v0.5) · [Starting revision](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/32f746d80a3efef784c5b10600bd3e7074f43d89)

**Local playtest build.** The five-minute frame budget is still open. The ZIP contains the Xcode project, editable assets and sources, reference solutions, tests, audio and launch script. Use [the Mac commands](../README.md#start-on-a-mac) for the standard journey. Pass `-dailySeat` to the launcher for the archive and album. New venue types and the unhurried mode are out of scope.

## Automated results

[Portable log excerpts](evidence/v0.5/portable.log) come from [run 49897463838](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49897463838). The simulation and assets use the same 48-stop catalogue in the ZIP. Timing is runner-specific.

| Test | Measured outcome |
| --- | --- |
| [Verification](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49897463838/job/153774730293) | Swift 6.0.3, 124 tests passed. All 48 replay witnesses and both campaign routes matched. The static second stop cleared the strict 500-session rerun. |
| [Deep properties](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49897463838/job/153774730762) | 124 tests passed. Improving paths found for 6,316 sampled unhappy arrangements. |
| [Preview](../tests/regressions/ReadingPreviewTests.swift) | 118,033 numeric forecasts checked at landing, 59,011 with guard on. Zero wrong numbers. Another 2,955 forecasts withheld the number. |
| [Camera](../tests/regressions/OffscreenTests.swift) | 48 stops × 3 devices × 3 zooms × 200 positions. All 235,949 clipped unhappy rider observations had one marker. |
| [Sign layout](../tests/regressions/SignBudget.swift) | The p99 of 10,000 placements of up to 12 riders was 13.347 µs against the 1,000 µs ceiling. This measures placement alone. |
| [Daily Seat](../tests/regressions/StageUniquenessTests.swift) | 3,650 consecutive UTC dates generated twice with distinct signatures and guarded solutions at par 6–12. |
| [Campaign](../swarm/reports/stages.md) | 24,000 sessions at seeds 227–276, both guard settings. All 96 comparisons passed. In 658,967 probes there were no blocks or faults. Minimum greedy advantage over random was 58.8 percentage points. Worst step p99 was 12.27 µs. All 47 timed stops met 4–12 exchanges per minute. |
| [Classic](../swarm/reports/nightly.md) | 5,000 sessions per guard setting at seeds 227–1,226 × 18,000 ticks. Zero invariant or latency failures in 180 million ticks. Worst persona p99 was 14.73 µs. |
| [Mutation](../swarm/reports/mutations.md) | 73 of 73 injected changes detected. Each detection required a successful build and a failing targeted XCTest. No surviving edits or tool errors. |
| [Sound](../tools/audio/Loudness.log) | The mix checks cover the six newly quoted melodies. Voice allocation, reserved stamp playback and ducking are tested separately. Device listening remains open. |

The report supplied aggregate failure counts without original input traces. The [replacement seed set](../replays/seeds/preview-v04.json) reproduces 145 false v0.4 predictions on unchanged rooms, including 123 stop endings and 22 exterior changes. These are independently reconstructed cases. The deep test also samples new situations across the complete route.

## Opening results

The [novice bot](../tests/properties/INV-61.swift) reads the signs and ticket, takes 1.5–3 seconds per decision and has a 15% chance of trying a wrong seat. It made 830 mistakes in 5,220 attempts. Reaching all happy at least once on every opening succeeded in 199 of 200 seeded runs. This criterion does not measure human understanding or a perfect stop.

| Stop | Recorded par | Clearances | Median first correct swap | Median first all happy |
| ---: | ---: | ---: | ---: | ---: |
| 1 | 1 | 200/200 | 2.82 s | 2.82 s |
| 2 | 2 | 200/200 | 2.75 s | 5.68 s |
| 3 | 3 | 199/200 | 2.77 s | 5.68 s |
| 4 | 5 | 200/200 | 2.77 s | 8.60 s |
| 5 | 6 | 200/200 | 2.77 s | 8.65 s |
| 6 | 7 | 200/200 | 2.78 s | 13.72 s |
| 7 | 8 | 200/200 | 2.77 s | 9.48 s |
| 8 | 10 | 200/200 | 2.77 s | 8.65 s |

## Design comparisons

The rejected designs were screened in temporary models. Only the selected paths are in the app. The screens do not establish end-to-end performance for six alternate native implementations.

| Comparison | Retained | Other candidates and reason |
| --- | --- | --- |
| [S-A](decisions.md) | A · rewrite the bus lessons | Three bridges required 51 stops and 153 lanterns. A delayed arrival left an eight-move jump. The retained route keeps 48 stops and the 100-of-144 ending threshold. |
| [S-B](zoom-screening.md) | A · margin markers | A one-row note missed 27,003 clipped seats in the capacity model. Auto pull-back forced 56,221 camera resets. |
| [S-C](decisions.md) | A · arrow and tilde | Hiding the arrow removed all 145 signals. A dotted number still made 145 false numeric promises. |
| [S-D](zoom-screening.md) | A · cache geometry, provisional | The model needed ten layout calls in 300 frames. Both the synchronous worker handoff and atlas strategy still placed signs every frame. The native stress test exercises the selected design only. |

## Human and device scope

[H1–H4](Playtest.md) remain open. No five-player test, physical SE readability check, iPhone thermal run, physical iPad review, spoken VoiceOver walkthrough, Bluetooth test, live StoreKit purchase, TestFlight rollout or independent QA score is claimed. The older alternate journey constructor and scoring branch are excluded from the app and retained in Swift Package tests for the older replay fixtures. The optional extra grace period for exterior changes was left at the existing 144-tick advance warning. The first SE reading trial uses a 22 pt minimum pending H1.

## Frame budget · open

The [concert](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49896856888/job/153772464559) and [crowd](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49896856888/job/153772464596) were separate Release simulator processes at `4cdd287`, before the format pass, exhaustive VoiceOver switch and updated test reporting. Both measured five minutes after two seconds of warm-up. The iPhone 17 Pro simulator ran iOS 26.5. Both runs missed INV-68. This build remains a playtest candidate.

| Scene | Intervals | p95 ms | Peak ms | Over 33 ms |
| --- | ---: | ---: | ---: | ---: |
| Concert | 17,737 | 18.268 | 1,082.109 | 62 |
| Synthetic crowd, 200 riders and 48 signs | 17,345 | 16.667 | 2,996.637 | 212 |
| Target | | ≤16.7 | ≤50 | ≤1 per minute |

The concert measures elapsed wall time between SpriteKit callbacks. Counts above 33 ms were 17, 13, 13, 10 and 9. The largest gap began 154.35 seconds after warm-up. The clock continues through the concert restart. Inspect the [interval CSV](evidence/v0.5/Performance.csv) or repeat the analysis with `python3 ci/performance.py docs/evidence/v0.5/Performance.json`.

The crowd uses SpriteKit timestamps. The initial validator stopped when 600 selections produced 599 placement calls. The scene alternates anchor positions every half second. A missed phase can return to the same geometry and reuse a cached result. The revised validator reports the timing even in that case and still fails the budget. Maximum measured sign placement cost was 0.765 ms. The longest interval recorded only 5.833 µs of layout work. The available clocks cannot attribute the remaining delay to a specific part of the game or to the host. See the [raw profile](evidence/v0.5/StressProfile.json) and [summary](evidence/v0.5/stress.txt).

Keep the 15% rendering-code reduction on hold until the performance prerequisite passes. The next diagnostic is an Instruments trace on a physical phone, comparing the sign, note and ticket signposts with the long intervals. No device performance result is implied.

## Simulator results

[Clean ZIP and iPhone](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49897463838/job/153774730917) · [iPad](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49897463838/job/153774730724) · [Combined 234 rows](evidence/v0.5/frames.csv) · [Release gallery](Captures/README.md)

At `328bfcd`, the standard and Arcade source passed native type checking. The clean ZIP ran the standard Debug and Release targets. Both returned the same 18,600-tick replay hash of `20ec41eedc13b23c`. The 27 Debug and 27 Release screenshots were reviewed as contact sheets. Every venue's baked shell and glazing passed the component test in both configurations. The [13-image manifest](Captures/manifest.json) binds each JPEG to its checksum, source fingerprint and capture commit.

| Profile | Play aperture / safe width | Minimum gap | Longest entry | Tap to note | Marker observations |
| --- | ---: | ---: | ---: | ---: | ---: |
| [iPhone](evidence/v0.5/iPhone.csv) | 458 / 750 pt (61.1%) | 8.0 pt | 1141 ms | 6.19 ms | 69 |
| [SE](evidence/v0.5/SE.csv) | 441 / 667 pt (66.1%) | 8.0 pt | 1152 ms | 17.81 ms | 66 |
| [iPad](evidence/v0.5/iPad.csv) | 909 / 1376 pt (66.1%) | 8.0 pt | 1150 ms | 7.61 ms | 44 |

There were 78 measurements per surface. They cover six venues at three zooms and four moments plus four Dynamic Type samples, one accessibility swap and one undo. The note scaled from 13 to 44 pt. No control overlapped the playing area. The marker count includes repeat appearances across frames. The audit invoked one marker to centre its rider on each surface. Tap time measures handler entry to note update and excludes touch delivery and display refresh.

The simulator SE profile is a 667 × 375 pt child view without host insets on the larger phone. The iPad test product requests landscape and its headless screenshot may be rotated inside a black border. The measured canvas is 1,376 × 1,032 pt. The app uses normal resizable iPad windows. The QA selectors invoke the production swap actions and verify the pre-swap hash after undo. Confirm actual spoken navigation and physical framing in H2–H3.
