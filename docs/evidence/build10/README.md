# Build 10 · Phase 1 evidence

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
