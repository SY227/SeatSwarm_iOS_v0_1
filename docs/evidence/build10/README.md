# Build 10 · Verification history

[Simulator source](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/8a0bcef2f01c47ee1feb1eff127d9f4e70c0b823) · [Latest branch runs](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions?query=branch%3Arelease-ready) · [Play worksheet](device-pass.csv) · [Purchase worksheet](purchase-pass.csv)

The CI transcript fix changes no build input. The gallery, bundle, local purchase configuration and game files match the simulator source exactly. A passing run still requires all branch workflows on one revision.

| Check on [7850481](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50230272819) | Result |
| --- | --- |
| [Three Concert and three stress runs](7850481/frame-report.md) | PASS. Worst main-thread CPU p95 2.348 ms, peak 23.828 ms. No app stalls, play-time art misses or dropped cues. The longest host pause was 1,543.948 ms. The iPhone still needs the strict trace. |
| [Frame and restart details](7850481/7850481.csv) | Each Concert restart presented once. The three stress runs preserved the rider and sign workload. |
| [Replays](7850481/replays.tsv) | PASS. 20 per configuration. Maximum dispatch 6.20 ms in Debug and 1.84 ms in Release. |
| [Settlement controls](7850481/mutant-verdict.json) | PASS. Both deliberate defects failed at the expected assertion. |
| [Original 27.2 verdict](7850481/store-27.2-original.csv) | FAIL. The [third XCTest log](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50230272819/job/154918394774) had exit 0, 17 passing tests and 13 settlement checks. An [audio diagnostic](7850481/carc.log) split one case name. The parser reported 16/17. |
| [Re-parsed evidence](7850481/transcripts.log) | 9/9 and cold passed on both [26.2](7850481/reparsed-store-26.2.csv) and [27.2](7850481/reparsed-store-27.2.csv). [26.5](7850481/reparsed-store-26.5.csv) matched FB22237318 exactly. Raw results remain available, including the [original log digest](7850481/raw-log.sha256). |

The [CI repair](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/46aaa86c8fcff9df4d83d9d3d863a3ec86455a6d) only recognizes the complete observed audio rate-limit diagnostic. It never supplies a missing XCTest case or changes a test result. Twelve negative controls include failed, skipped, missing and duplicate cases, an unrelated failure, a late transaction and a nonzero XCTest exit. The acceptance run is independent of these earlier results.

# Phase 1 presentation update

[Source](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/8a0bcef2f01c47ee1feb1eff127d9f4e70c0b823) · [G3 capture run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50226337254) · [13-image manifest](../../Captures/manifest.json) · [Source evidence](8a0bcef/)

Source SHA-256 · `c8fe653030dcc2e94da8c3839784100ddd3178d777434cd446e263b303dfa1c5`

The simulator built both configurations from the archive. All three layout reports contain 78 rows with at least 8 points of clearance and no overlap. Both replays ended at tick 18,600 with hash 20ec41eedc13b23c. The ticket, paper and rider-detail checks passed together with the 186 Swift tests. Check the [gallery revision on the release branch](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions?query=branch%3Arelease-ready) for the independent acceptance run.

## Evidence before this change

[All six profiles on 3d2f3fd](3d2f3fd/frame-report.md) passed the artwork, audio and selection checks. Every Concert run passed. [The three restart frames](3d2f3fd/3d2f3fd.csv) each presented one state. Stress 3 still failed the CPU budget in the frame after selection 170. [That interval](3d2f3fd/selection.json) is a permanent negative control. The fix prepares the background and retains the detail pages so a repeated selection can reuse its existing layout. The full workload and CPU limits remain in force.

# Earlier restart and audio verification

[Source](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/0ccaccfd28d48a43e03cf5e10e969c6e24183eff) · [G3 gallery](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50217795534) · [Manifest](../../Captures/manifest.json) · [Current branch runs](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions?query=branch%3Arelease-ready)

Source SHA-256 · `241ab237ef69a1b85a9f886417fe070d77e86edcc3cd88dfab19ea6588e34f33`

The [new source evidence](0ccaccf/) includes separate Debug and Release hash checks and three layout tables with 78 observations each. All rows had at least 8 points of clearance with zero overlap. The runner produced 27 images per configuration. The gallery commit changes only evidence, captures and checksums. Its full checks must pass on that revision. The earlier measurements below remain attached to the revision that produced them.

## Why this revision was necessary

[8b913ae](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50209572031) cleared the StoreKit and audio checks. The cold probes and 9/9 runs passed on both [26.2](8b913ae/store-26.2.csv) and [27.2](8b913ae/store-27.2.csv). All six full suites passed 17/17 with 13/13 settlement checks and no finish errors. The [26.5 diagnostic](8b913ae/store-26.5.csv) reported only FB22237318 before purchase. Both [mutation tests](8b913ae/mutant-verdict.json) and [40 replays](8b913ae/replays.tsv) behaved as expected.

The [six profiles](8b913ae/frame-report.md) had no art misses or cue drops. The slowest cue took 11.5815 ms. [Two frames](8b913ae/8b913ae.csv) broke the 33 ms CPU ceiling. One presented both the last and restarted room in one interval. The other spent 33.222 ms on the main thread handling an audio snapshot. The updated scene presents a live restart on the next normal scene update. Run-loop wake-up now occurs off the producer thread. The prior samples are pinned as negative controls, with no changes to the budgets, clocks or replay workloads.

# First performance and checkout correction

The [source commit](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/055148bc7a613b0212c18e8de080f5d64e924b40) includes two fixes after the [first gallery run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50196233226). The [simulator runner](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50206581912) generated the [new manifest](../../Captures/manifest.json) and all 13 Release images on that source. This evidence-only revision must independently pass [the full release checks](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions?query=branch%3Arelease-ready). See the verification report issued with the download for the verdict on that revision. No later feature work or manual sign-off is implied.

**Source SHA-256** `3ff191d0da2319265bbfe48b778078af50617606a4a87c887bb5b29c9a0f65a5`

| Evidence | Observed |
| --- | --- |
| [Earlier profiles](a44f459/frame-report.md) | Concert 2 exceeded both the app and audio limits. [The failing sample](a44f459/concert-2.json) must remain red in the regression replay. |
| [Recorded StoreKit failures](a44f459/store-27.2.csv) | Four missing settlement observations across the three original full suites. [Two targeted mutations](a44f459/mutant-verdict.json) failed precisely as expected on 26.2. |
| Swift controls | The prior scheduler probe delivered 2,003 commands in order per producer and detected all three music loops. Clock, wake-up and startup changes retain the same original audio-wait budget. |
| [Source simulator results](055148b/) | All 54 Debug and Release images available. Both 18,600-tick replay hashes match. The three layout files each have 78 observations, at least 8 pt clear and zero overlap. |

# Initial gallery import

Branch [release-ready](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/release-ready). This index distinguishes the source run from the required full run on its gallery commit. Follow [the branch checks](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions?query=branch%3Arelease-ready) to see the latest results. An open row holds the release.

| Revision | Purpose |
| --- | --- |
| [758f624](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/758f624) | Last Build 9. [Frozen input digests](build9.sha256) |
| [717e40e](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/717e40e) | [Failing baseline](preflight.log) before fixes |
| [50e2f17](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/50e2f17) | [Observed cancellation](concurrency.log) |
| [2e8015c](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/2e8015c) | [Source simulator capture](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50192793378/job/154794315843), [release checks](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50192793460), [unlock](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50192794409) |

## Source measurements

The [source release check](source/release-check.log) recorded one failure, the old gallery. The follow-up commit imports the runner's 13 JPEGs and [manifest](../../Captures/manifest.json). Six JPEGs changed. The 27 Debug and 27 Release frames were reviewed, including both zoom levels at all six venues. Both [Debug](source/Debug-replay.txt) and [Release](source/Release-replay.txt) reproduced 18,600 ticks with hash 20ec41eedc13b23c. See [phone](source/iPhone.csv), [SE](source/SE.csv) and [tablet](source/iPad.csv) for measured layouts.

| Invariant | Evidence at gallery import | Required before moving on |
| --- | --- | --- |
| 171–172 | [A retained, B and C removed](swarm/passstore/README.md). [Portable controls](source/portable.log) passed. | Live 26.2 and newest including both recovery tests, cold probes and two mutation failures. |
| 173, 175 | [Concert 3](source/concert-3.txt) measured 17,897 CPU timelines, 1.924 ms p95, 27.923 ms peak, 43 host pauses and zero app stalls. | Three Concert and three stress runs on one SHA. |
| 174 | Update stall, render stall, pause, pause with stall and device wall-clock controls passed. | Repeat with the gallery. |
| 176 | Three superseded pushes cancelled. | Check all five workflow definitions on each run. |
| 177 | Source digest e11e9e2fe3a41fb96523497aab129e03b8ab7389e7eb9210b74cda79731f59ae | G1 and UG-1 must both accept the new evidence. |
| 178 | 0.9.0 (10) passed the identity check. | Preserve product, bundle and local store settings. |
| 179–188 | Blocked by the single-commit Phase 1 requirement at import time. | No upgrade or rating claimed. |

The six RG-5 jobs passed on the source, including 115/115 detected mutations. The launch and entitlement mutations are separate hosted tests. Stop 9 remains at the audited 1,503/2,000 Gold outcomes. The proposed upper band is 75%, so this is a documented exception of 0.15 percentage points. Phase 1 preserves the shipped thresholds. [Blank device sheet](device-pass.csv) and [blank sandbox sheet](purchase-pass.csv) are for Simon.

## Phase 1 acceptance

[7049424](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/70494241e131438453072bac59202ce24b0c796a) passed [all 29 required jobs](7049424/checks.json) before D83. The earlier rows above describe the first capture pass and preserve the failed baselines.

- [Release gate](7049424/release-check.log), [independent regrade](7049424/audit.log) and [profiles](7049424/7049424.csv).
- [26.2](7049424/store-26.2.csv), [27.2](7049424/store-27.2.csv), [26.5 diagnostic](7049424/store-26.5.csv) and [mutations](7049424/mutant-verdict.json).
- [Replay timings](7049424/replays.md) and [six captures](7049424/frame-report.md).

For later phases only the evidence commit on release-ready requests the full and tablet jobs. Source preflights use build10-gallery-source. The gallery check stays red there until fresh captures are imported.

## Optional modes and final polish

[Phase 2](phase2/README.md) includes the Swift, gallery and mode preflight. The [subsequent failure](913a71c/album.log) is retained against the original five-section expectation. Phase 3 incorporates the correction and verifies the same unchanged hosted cases. See [pacing](swarm/pacing/README.md), [motion](swarm/feel/README.md) and [final source](phase3/README.md). The QA package is produced from the final Actions artifacts after publication to avoid invalidating the source manifest with its own run logs.
