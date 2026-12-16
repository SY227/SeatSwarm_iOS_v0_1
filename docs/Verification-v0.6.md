# Seat Swarm · Every Seat Counts

iOS 0.6.0 · Build 6 · December 16, 2026 · [v0.6](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/v0.6) from [69da7a5](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/69da7a5c21872c33d25ec311e910624c129f6af7)

**Local playtest.** Use [the Mac launcher](../README.md#start-on-a-mac) for a clean simulator install. Release approval is open. The physical trace, hardware checks and five-player results have no entries in this build. The distribution report records the final Git revision and ZIP digest. The internal SHA256SUMS covers every payload file.

## What ran

The [portable excerpts](evidence/v0.6/portable.log) identify the tested revision and jobs. Reproduce them from the project root. Swift jobs use the pinned 6.0.3 toolchain on hosted Ubuntu. The geometry and rendering jobs use Xcode on hosted macOS.

| Check | Outcome |
| --- | --- |
| Swift · [run 49917840683](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49917840683) | `make verify` passed 154 tests. Formatting, Release builds, stage witnesses, both campaign endings and the eight-room SW-1 smoke run passed. The smoke run covered 194,770 pairs. |
| Deep properties | 154 tests passed again. The deep run checked 924,840 campaign transitions, 111,600 generated transitions per flag and 100,000 generated transactions per flag. It rejected 395 truncated saves and 10,000 mutated saves. |
| Exact numbers | 118,513 numeric predictions, zero mismatches and 2,940 uncertain cases. Uncertain landings use a tilde. |
| [Mutations](../swarm/reports/mutations.md) | 115 of 115 deliberate changes detected. All mutants built. Zero tool errors. |
| [Classic](../swarm/reports/nightly.md) | Two runs of 5,000 sessions × 18,000 ticks, totaling 180 million simulation ticks. No invariant or latency failure. Neither metadata bit enables a live refusal. |
| [Campaign](../swarm/reports/stages.md) | 24,000 complete simulations across 96 paired room comparisons. All passed. Greedy chains fired in 7,758 of 41,216 commits from stop 9, or 18.82%. Of those, 1,200 involved at least three riders. No opening chains at stops 1–4. |
| [Human-speed model](lanterns.md) | In 200 paired trials per room the silver-or-better minimum was 90%. Minimum gold was 50% at stops 1–8 and 35% later. Novice gold was at least 98.5%. Lantern Night took one trip for 134 of 200 seeds. |
| [Archive](../tests/regressions/StageUniquenessTests.swift) | Four families. The generator covered all seven pars from 6 to 12. Each sliding year contained at most 92 dates from one family. |
| [Save continuity](../tests/regressions/PausedV5Tests.swift) | The previous 48 recorded routes, 460,620 ticks and 504 input commands matched their archived digests. Old paused rooms were loaded, transferred and saved again. Theater 24 also exercised undo and the changed seating graph. |

**Scope of the numbers.** The calibration and scoring samples use the same seeds. The simulated human takes five to eight seconds per choice, misplaces about one in five riders and can undo a mistake. A human panel still needs to validate this timing. The stop 2 cap is 60 seconds. Pace there counts the time through settlement on its recorded solution. Using the full cap would give two moves per minute. See [the pacing decision](decisions.md).

## INV-79 through INV-99

A pass covers the stated environment and sample. “Box” means source checks or headless Swift. “Sim” means a native app on Apple’s simulator. “Open” marks missing evidence, including physical measurements.

| ID and check | Status | Surface | Observation |
| --- | --- | --- | --- |
| 79 · Public name | Pass | Box + sim | Seat Swarm in the plist and title. SeatSwarmKit package. Original bundle ID. |
| 80 · Every seat | Pass | Box | 1,298,748 queued drops plus 20 separate departure boundary cases. |
| 81 · Visible inventory | Pass | Box + sim | 556 textured seats across 48 rooms per profile. Slot and hit lists match. The conductor is a prop. |
| 82 · Release outcome | Pass | Box + sim | 4,064 opening targets, 384 own seats and 384 outside cases. The scene exercised land, cancel and outside. |
| 83 · Departure | Pass | Box | All 10 stops. The original seat was occupied before reboarding. The nearest available seat was chosen. Replayed 99 arrival races. |
| 84 · Lanterns | Pass | Box | 9,600 human and novice pairs. Every room cleared the award thresholds. Stop 2 gives silver for a 20-second solution. |
| 85 · Hitch attribution | Open | Device | No physical iPhone Instruments recording. CSV validator self-tests passed. |
| 86 · Daily variety | Pass | Box | 3,650 UTC dates generated twice. Four families, seven pars, distinct signatures. |
| 87 · Markers | Pass | Box + sim | 22,456 arrangements at 401 widths and 3,383 additional seeded narrow cases. Three iPad widths. |
| 88 · Restart | Pass | Box + sim | Keep playing preserves the room. A second explicit action restarts it. |
| 89 · Back | Pass | Box + sim | Every journey screen has a route back. Crossing Back retained 24 lanterns in the simulator. |
| 90 · Wish demos | Pass | Box + sim | Four seconds of idle time in the rule test. The first Duckling demo ran on the simulator. Reduce Motion uses a still cue. |
| 91 · New ideas | Pass | Box | 48 campaign lessons and the Daily archive pass the rule introduction checks. |
| 92 · Feedback | Pass | Box + sim | Commit-based effects, one adverse result and one recovery chain. All measured stamp requests within 100 ms. |
| 93 · Cosmetic chains | Pass | Box | The effect reader leaves replay hashes and scoring unchanged. Opt-out covered. |
| 94 · Surprises | Pass | Box | 40 campaign changes, 144 ticks of notice and solution checks within par plus two. No bus or Daily surprise. |
| 95 · Next stop | Pass | Box + sim | A single action advanced from the first result to playable stop 2 within three seconds. Map remains available. |
| 96 · Permanent album | Pass | Box | Human-speed bot collected 48 gold stickers in 59 attempts, 14 sweeps, every wish and four Daily families over 30 dates. |
| 97 · Story reach | Pass | Box | 18 distinct beats. Across 12 trips the novice earned 210 of 216 available stamps. The human-speed model earned 214. |
| 98 · Skip safety | Pass | Box | Earned stamps are saved independently of the postcard and vignette. |
| 99 · Old saves | Pass | Box | Journey, album, paused checkpoints and previous replay digests checked with fixtures. On-phone upgrade remains manual. |

## SW-1 · Where a rider can land

| Probe | Build 5, default guard | Build 6 |
| --- | ---: | ---: |
| Rider and target pairs | 324,996 | 1,298,748 |
| Refused | 208,154 (64.0%) | 0 |
| Silent refusals | 208,154 | 0 |
| Permanent locks | 4 in 3 rooms | 0 |
| Temporary holds | 10 stops and 54,680 locked seat-ticks | 0 |
| Inactive cab figure | Dog portrait on a cushion | Separate conductor behind a partition |

The starting counts came from the supplied QA audit of `69da7a5`. That probe sampled every two seconds. Its original trace was unavailable. [SW-1](../tests/regressions/EverySeatTests.swift) now samples every second on a seeded route, for both historical flag values. Each trial starts from an independent copy of that second’s state. It drops a seated rider on another visible slot, waits for the actual commit and checks the destination, rider, mood and count. All 476,824 worsening choices landed. That number is a new mood classification. It does not recreate the earlier refusal count.

The café now has 11 seats at stop 15. The theater has 11 and 10 at stops 23 and 24. The 48 stages contain 556 seats in total. [The per-room CSV](evidence/v0.6/sw1.csv) gives the counts. Replay fixtures cover the previous [arrival race](../replays/seeds/reboarding-v06.json), all [48 earlier checkpoints](../replays/seeds/checkpoints-v05.json) and [stop 2 at human speed](../replays/seeds/stop-2-human.json). The earlier narrow-window scan supplied only the count of missed layouts. The seeded 3,383-case regression recreates that class of failure.

## Native comparisons

GitHub Actions [run 49918881900](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49918881900) checked out the comparison source at `9287b9b`. Six studies used three isolated Release branches each. An earlier run reused a cached app between some variants. Those results were discarded. Each rerun used separate build products, removed the previous test installation and checked the candidate reported by the app.

| Study | Retained | Removed A | Removed B | Removed C | Tradeoff |
| --- | --- | --- | --- | --- | --- |
| S-E | Open | — | — | — | A device trace must identify the cause before alternatives can be compared. |
| S-F | B · grumble | d97b0b5c7 | a3eebd600 | 0518bdbc5 | Count-only lacks the reaction. Undo-only misses the reason. Verify the rider response with H1. |
| S-G | C · first solve | 2f2eb86db | f0ce8b301 | 525f5e305 | At 20 seconds A gave bronze, B gold and C silver. See the paired trials in the lantern report. |
| S-H | A · four | 25d1316e2 | f7bf6bd1e | 1ccdaffa1 | The smallest generator covered all seven pars and the required variety. |
| S-I | A · top strip | 1b33fa39c | b2fa28a92 | 21661a81b | Eight direct targets. B adds a tap. C changes the zoom without input. |
| S-J | B · vignette | 748de4974 | 502d669ac | e76875a26 | Adds the in-room pose with the permanent stamps. H5 recall is pending. |
| S-K | B · spark | 022464f70 | f3212e6e8 | cd45d8362 | The recovery test lit three riders. The spark and chord leave the result unchanged. H5 preference is pending. |

The removal columns identify reverts of temporary build settings in isolated runner clones. Even the selected experiment was cleaned up. The live implementation is in the shipping source. See [A](evidence/v0.6/native-A.tsv), [B](evidence/v0.6/native-B.tsv) and [C](evidence/v0.6/native-C.tsv) for full candidate and revert IDs and the measured app responses. The commits in those temporary clones are separate from the remote history. [ffb32f7](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ffb32f73d0b7bd21e66a92f9e633587322e2f126) removed the alternate paths from the shipping source. These are engineering selections. The comparison exercises in the simulator do not measure human preferences. The verifier reconstructs all 36 commit IDs from the study base tree, compiler flag, parent, timestamps and commit messages. The TSV files and [object metadata](evidence/v0.6/native-objects.json) allow the same check in a ZIP without Git history.

### What each native run measured

| Study and observation | A | B | C |
| --- | --- | --- | --- |
| F · adverse response dispatch CPU | 494 µs, count | 784 µs, grumble | 119 µs, undo |
| G · solve at 20 seconds on stop 2 | 1 lantern | 3 lanterns | 2 lanterns |
| H · 30 dates per candidate | 4 families, 7 pars | 6 families, 7 pars | Composed 6 families, 7 pars |
| I · eight off-screen riders | 8 direct targets | 8 after expansion | Zoom fell from 1.8× to 1× |
| J · stamps, vignette participants, map guests | 2, 0, 0 | 2, 3, 0 | 2, 0, 2 |
| K · three-rider recovery dispatch CPU | 219 µs, chord | 431 µs, sparks | 298 µs, posture |

These are individual native observations. S-F B retained the requested sound and posture despite its CPU overrun. S-K B added the requested visible sweep. The shared simulation does not model different player reactions to each variant. Its 6,709 undo actions across 42,840 intended targets cannot rank F variants. The actual choice still needs the five-player study.

## Simulator review

The [final simulator run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49919197169) used [7b059af](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/7b059afb568ab194ab3a1f1754c5e46d45cab3ec). The clean source archive was extracted, checked and launched on iPhone 17 Pro with Xcode 26.6 and iOS 26.5. The tablet used the iPad Pro 13-inch (M5) profile. Both the standard and Arcade targets passed native type checking. Both Debug and Release recorded 27 screens and matched the 18,600-tick replay hash `20ec41eedc13b23c`. Visual review covered all 54 Debug and Release screens. The [gallery](Captures/README.md) includes 13 Release images, each tied to the app fingerprint in its [manifest](Captures/manifest.json). Swift verification passed again after the landing optimizations.

| Profile | Play aperture / safe width | Smallest gap | Longest entry | Tap to note | Markers |
| --- | ---: | ---: | ---: | ---: | ---: |
| [iPhone](evidence/v0.6/iPhone.csv) | 458 / 750 pt (61.1%) | 8.0 pt | 1147 ms | 9.96 ms | 69 |
| [SE](evidence/v0.6/SE.csv) | 441 / 667 pt (66.1%) | 8.0 pt | 1143 ms | 18.48 ms | 66 |
| [iPad](evidence/v0.6/iPad.csv) | 909 / 1376 pt (66.1%) | 8.0 pt | 1179 ms | 5.49 ms | 44 |

[234 measured frames](evidence/v0.6/frames.csv) cover six venues, three zoom levels, four moments, four accessibility text sizes, a VoiceOver action and undo. The compact SE sample uses a 667 × 375 pt inset-free child view. The iPad audit uses a landscape test product with three UIKit widths. They are simulated windows. Tap time starts at handler entry and excludes display refresh.

| Profile | Pause, Back and entry | Landing dispatch |
| --- | --- | --- |
| iPhone | Restart keep and confirm passed. Crossing Back preserved 24 lanterns. Next stop 1.458711624999978s. | PASS S-F=B S-K=B commits=2 own=1 outside=1 worse=1 chains=1 size=3 dispatchCPUus=1038.21,1029.46 stampDispatchMS=9.47,2.33 |
| SE | Restart keep and confirm passed. Crossing Back preserved 24 lanterns. Next stop 1.5499222916666895s. | PASS S-F=B S-K=B commits=2 own=1 outside=1 worse=1 chains=1 size=3 dispatchCPUus=773.71,351.71 stampDispatchMS=4.35,0.51 |
| iPad | Restart keep and confirm passed. Crossing Back preserved 24 lanterns. Next stop 1.5447277916666735s. | PASS S-F=B S-K=B commits=2 own=1 outside=1 worse=1 chains=1 size=3 dispatchCPUus=855.29,549.00 stampDispatchMS=3.20,0.87 |

The recorded CPU samples cover scheduling the response to a worsening move and the reverse chain. Dispatch latency ends at the audio request. Neither field measures audible output, GPU work or a distribution of whole-frame CPU time. **The 0.5 ms CPU goal was missed.** 5 of the six sampled Debug events exceeded 500 µs. Peak dispatch cost was 1038.21 µs. The longest time from commit to stamp request was 9.47 ms. These are separate thresholds.

## Frame time and hardware

The five-minute simulator targets are p95 at or below 16.7 ms, a peak at or below 50 ms and at most one interval over 33 ms per minute. The earlier [concert run](evidence/v0.6/earlier/Performance.csv) at `ffb32f7` had a 3,703.810 ms peak near 24.53 seconds. Its [stress scene](evidence/v0.6/earlier/stress.txt) peaked at 469.975 ms. The final profiles follow the change to precompute dust, spark and seat actions and skip an unnecessary audio seek. The repeat concert recorded 83 intervals above 33 ms, including 46 above 50 ms. The longest occurred at 26.91 seconds after warm-up. **INV-68 failed.**

| Five-minute Release simulator profile | Raw result |
| --- | --- |
| [Concert intervals](evidence/v0.6/Performance.csv) | 17,544 intervals. p95 18.262 ms. Max 942.158 ms. >33 ms per minute [26, 9, 18, 19, 11]. INV-68 frame budget exceeded |
| [Stress room](evidence/v0.6/StressProfile.json) | Stress room 200 riders and 48 signs over 300.000 seconds, 17739 intervals. p95 16.667 ms, peak 260.564 ms, 110 intervals above 33 ms. 605 layouts, cached path p99 68.54 µs, 605 selections and 1216 rider voice requests. Stress room exceeded its frame budget. |

The earlier 1,082 ms gap near 154 seconds is still unattributed. Callback times cannot identify the responsible thread, stack or system work. The supplied report measured 5.8 µs of sign placement within the long frame. Sign placement alone cannot explain it. The new build marks frame and render preparation, signs, note, ticket, cues, textures, saves and checkpoint work for Instruments. Follow [DeviceTrace](DeviceTrace.md) to gather a physical trace and test interval coverage. No device CSV was synthesized.

## Scope and decisions

- Build 6 uses the proposed cast. The three arcs are seating predicates. Dog’s window, Bunny and Cat’s proximity and Duckling’s independence are optional goals. A surprise can change an extra wish without invalidating a solved room. Eight surprises accompany real reboarding. In the other 32, the portrait makes a round trip while its seat remains usable.
- Seating and marker checks use seeded states and UI actions. They do not provide exhaustive coverage of finger delivery, controller input or audio. The archive restores prior content only for historical replay and migration. Purchase transactions were outside this pass.
- The launcher chooses Device Hub for the booted phone on Xcode 27. Automated fixtures verified the target URL and the older Simulator path. The hosted jobs run headlessly. They do not establish whether a window came to the front on Simon’s Mac.
- The physical iPhone trace is required before choosing S-E and attempting the conditional 15% render-path reduction. Neither was performed. The [Gate H worksheet](Playtest.md) still needs five first-time players, a physical SE, iPhone and iPad, spoken VoiceOver, audio and interruption checks. There is no independent QA score or TestFlight submission.

## Reproduce

Run from the unpacked Xcode project on macOS with the pinned Swift toolchain for the portable checks. The full nightly run takes considerably longer than a simulator launch.

```bash
make verify deep mutate full-swarm campaign-swarm
make all-drops personas evidence
python3 ci/study_evidence.py --playtest
python3 ci/frames.py docs/evidence/v0.6/{iPhone,SE,iPad}.json
make ios-qa
SEAT_FRAMES_ONLY=1 SIMULATOR_DEVICE="iPad Pro 13-inch" make ios-qa
make performance
make stress
```
