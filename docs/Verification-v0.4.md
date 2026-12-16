# Roof-Off & Readable · Build 4

**Preference Seat Swarm 0.4.0** · [v0.4 branch](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/v0.4) · [Starting commit](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/6a94d7f040ea11ed255c0c71109db1012c1b4291)

This source distribution builds on macOS with Xcode. It contains the Xcode project, assets, 48 room definitions, Swift tools, replay witnesses and SHA256SUMS. The accompanying verification PDF identifies the final Git commit and the SHA-256 of the outer ZIP. The in-archive manifest checks the individual payloads independently of ZIP encoding.

## Reproduce the build

```bash
dest="$(mktemp -d "$HOME/Desktop/SeatSwarm-Build4.XXXXXX")" &&
ditto -x -k "$HOME/Downloads/SeatSwarm_iOS_v0.4.zip" "$dest" &&
cd "$dest/SeatSwarm_iOS_v0.4" &&
shasum -a 256 --quiet -c SHA256SUMS &&
make run-sim
```

For direct comparisons from that directory, use `bash Run_Seat_Swarm.sh -stage 20 -camera roofOff76 -showUIFrames`, `bash Run_Seat_Swarm.sh -stage 20 -signs off`, `bash Run_Seat_Swarm.sh -classic` or `bash Run_Seat_Swarm.sh -tools`.

## Phase evidence

The phases overlapped. The main [Build 4 verification run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49751409692) recorded solution inputs on the pinned Swift 6.0.3 runner. The generated stage JSON traces, one-second hash blocks and campaign result were imported together. [Gate excerpts](evidence/v0.4/hosted.log) identify each job. The [register](invariants.md) maps INV-01 through INV-59 to tests.

| Phase | Evidence | Observed result |
| --- | --- | --- |
| P0 · baseline | auto · [original run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49748456229) | 77 tests passed, both campaign paths matched and 40 stops met the pace band. The new persistence and input assertions then failed on the old behavior in [the initial test run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49749397774). Five retired scores were removed. |
| P0 · original entry | sim · [instrumented Build 3 panel](evidence/v0.4/hosted.log) | On the cold 874 × 402 pt simulator, the original panel was at x 218, y 6, width 438, height 76.67. It was still present at the final 2.5 s sample. |
| P1 · readout | auto · [truth and preview properties](../tests/properties/INV-44.swift) and [selection, retargeting and transit](../tests/regressions/SignContextTests.swift) | Must statuses, spoken phrases, checked wishes, pips and committed projections passed for guard on and off. Visibility changes preserve simulation hashes. A save with default sign preferences retains the earlier checksum. |
| P2 · camera | auto · [comparison table and methods](camera-screening.md) | Of the three projected poses, only roofOff76 kept the smallest rider above 40 pt and all 96 bus samples off the paths. Above-head signs fit all 76,800 nominal positions on the first attempt. No alternate camera or side-first rendering path ships. |
| P3 · floor plans | auto · [plan schema](floor-plans.md) and [recordings](../replays/golden/stages/) | 48 distinct stages, six plans, 524 solver swaps and 478,620 ticks in the guarded full-length traces. All 325 timed windows solved with either guard setting. The observed lowest SE target measured 56.19 pt. |
| P4 · visual geometry | auto · [measurements](evidence/v0.4/geometry.log) | The SE model recovered 480,000 of 480,000 sampled taps. A total of 560 seating boxes and 1,152 camera transforms passed. Minimum modeled clearance measured 8 pt. |
| P5 · onboarding and pace | auto · [curve](../tools/check_curve.py) and [per-stage medians](../swarm/reports/stages.md) | 47/48 stages in the 4–12 swaps/minute band. The first timed stop introduces avoidance. Stop 8 has par 10 and Stop 9 par 9. The finale takes 16 exchanges. |
| P6 · verification | auto · [make verify](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49751409692/job/153263477823) and [deep](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49751409692/job/153263477604) | Both runs passed 97 tests. The deep suite demonstrated improving routes from 6,503 sampled unhappy arrangements. Both campaign paths and the legacy golden traces matched. |
| P6 · mutation | auto · [make mutate](../swarm/reports/mutations.md) | 47/47 changes detected. Zero survivors or tool errors. |
| P6 · campaign | auto · [make swarm STAGES=all BOTS=500](../swarm/reports/stages.md) | 24,000 sessions, 32,500/32,500 solver certificates and 684,211 improvement probes. Zero blocks or faults. |
| P6 · stress | auto · [make full-swarm](../swarm/reports/nightly.md) | 5,000 classic sessions of 18,000 ticks per guard configuration. No invariant, latency, stall or unresolved-search findings. |
| P6 · audio | auto · [FFmpeg log](evidence/v0.4/audio.log) | 210/210 stream and mix checks passed, including peak checks for the three new short effects. Physical playback remains untested. |


| P6 · clean launch | sim · [macOS archive job](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49753141820/job/153269230086) | The clean launch step passed. It packaged, extracted, checked the manifest and ran `make run-sim`. The [portable recheck](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49753141820/job/153269229579) also passed against the checked-in recordings. |

## Simulator results

Xcode 26.6 used an iPhone 17 Pro and an iPad Pro 13-inch (M5), both on iOS 26.5 simulators. Debug and Release returned the same 18,600-tick replay hash, `20ec41eedc13b23c`. The [phone run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49751409692) extracted a fresh ZIP, checked its manifest, built Debug and Release, and captured 27 screens in each configuration. See [the eight handoff captures](RoofOff/), [tablet measurements](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49751409692/job/153263477370), [full frame table](evidence/v0.4/frames.csv) and [reproduction guide](../ci/README.md). The SE profile uses an actual 667 × 375 pt child SKView on the standard phone simulator with the host insets suppressed. This gives the SE layout without simulating SE hardware.

| Profile | Viewport, pt | Frame checks | Min gap, pt | Max overlap, pt² | Last banner removal, ms | Tap handler to note, ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| [iPhone](evidence/v0.4/iPhone.json) | 874 × 402 | 54/54 | 8 | 0 | 1136 | 16.57 |
| [SE](evidence/v0.4/SE.json) | 667 × 375 | 54/54 | 8 | 0 | 1143 | 12.47 |
| [iPad](evidence/v0.4/iPad.json) | 1376 × 1032 | 54/54 | 8 | 0 | 1162 | 7.74 |

The frame checks cover six venues at 1.0×, 1.55× and 1.8× for entry, drag and all-happy states. There are 18 more release checks per device. The banner had to leave the hierarchy before the simulation tick advanced. Z0 used the automatic deadline. Larger zooms exercised the skip callback. The drag harness compares the displayed forecast to a fresh projection and the spoken count to committed preferences. The tap timing starts inside the app and ends at the note update. It excludes touch delivery, refresh and display hardware. The tour drives the real handler and uses an isolated session. It does not measure finger-to-screen latency.

The 54 standard gallery images were reviewed in contact sheets. A separate entry still shows the banner from the timed check re-presented in a paused room. The mid-drag still uses the solver's reverse exchange, Owl toward Duckling. The ticket shows 7/8 → 8/8 before the swap lands. The tutorial also accepts Duckling toward Owl. The gallery and the measured tables were collected with the same app, content bundle, Xcode project and engine as this package.

### Concert frame intervals

| Configuration | Intervals | p50 ms | p95 ms | Peak ms | Over 25 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Debug | 224 | 16.67 | 16.67 | 414.80 | 3 |
| Release | 243 | 16.67 | 16.67 | 156.92 | 1 |

Both configurations met the 16.7 ms p95 target in this simulator sample. The peak and slow-frame count are included because p95 alone can hide hitches. The 24 interior/exterior comparisons in [Debug](evidence/v0.4/Debug-calm.txt) and [Release](evidence/v0.4/Release-calm.txt) stayed at or below 0.344 for relative saturation and 0.299 for relative Sobel edge density. The ceilings are 0.6 and 0.7.

## What changed during verification

An early load dropped 12 rooms where the passenger list disagreed with the occupied seats. The loader kept its rejection rule. The room data and a cast-consistency check now cover all 48. The first complete timed run then exposed positions with no score improvement in three exchanges. The [157 input records](evidence/v0.4/counterexamples.csv) were retained. The later run passed after 18 rooms were adjusted and regression tests added. The [decision record](decisions.md) explains the tutorial exception, the revised bus happiness calibration, sign placement and input choices.

## Scope

The 1.5× adjacent par and two-swap step tests start with the first timed stop. The tutorial needs one exchange. Its full-duration pace is below four per minute. A strict 1.5× progression from one would prevent an increase to two. The camera and sign alternatives were screened as projection models, without a five-person quiz. The new layouts preserve journey progress and settings. A paused Build 3 room must restart with its new seats.

A separate camera-only v0.3 happy-time table, a timed recording of the opening skip and end-to-end tap video were not captured. The controlled tests measure replay equality, entry release and the handler-to-note update directly. The phone run includes the real rendered views, plus an in-process drag harness. This is a local testing build.

**Human and device checks remain open.** No first-time player timings, adjacency answers or participant comments were collected. No physical iPhone 12 five-minute performance or thermal sample, hands-on VoiceOver, silent switch, interruption or haptic test was performed. [The worksheet](Playtest.md) includes the decision thresholds. Simulator performance is reported separately. The download is an unsigned Xcode project. It does not include a TestFlight upload or App Store submission.
