# Build 10 · Phase 1 follow-up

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
