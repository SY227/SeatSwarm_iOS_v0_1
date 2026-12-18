# Phase 3 source verification

[Source beb687c](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/beb687c64fab3af6bea7739721646768ea6a7b85) is the parent of the Build 10 gallery update. [Focused jobs](preflight.json) ran before import. The [old gallery check](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50288108255/job/155111097454) rejected the out-of-date fingerprint. The new [manifest](manifest.json) records all 13 Release JPEGs. The only changes allowed at import are captures, verification evidence and SHA256SUMS.

## Candidate checks

[Swift 6.0.3](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50288108255/job/155111097466) ran 217 tests. The [source transcript](source.log) includes 1,008 verified Rush waves, 120 Remix bot runs, the pacing comparison, motion observations, six haptic events, keepsake placements and the audio scenarios. The [native compiler](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50288108255/job/155111097126) checked Debug and Arcade. The [simulator tour](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50288108255/job/155111097446) produced 27 Debug and 27 Release views. The [layout job](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50288108255/job/155111097473) recorded the two departure menus at four widths, 16 standard and 16 additional live views and 12 postcards and endings. The six footer transitions passed at each of the four widths. The [offline check](views.log) repeated the layout assertions.

## Targeted five-minute profiles

Times in milliseconds. CPU includes the interval between callbacks. The simulator reports long wall intervals separately. These two samples are additional preflight evidence. The full run requires six fresh recordings against the gallery commit.

| Scene | Samples | CPU p95 | CPU peak | Host pauses | Longest pause | Cues | Cue max |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Concert](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50288108255/job/155111097540) | 17,560 | 2.411 | 24.231 | 138 | 452.883 | 68 | 6.301 |
| [Stress](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50288108255/job/155111097532) | 17,967 | 1.781 | 13.211 | 73 | 268.328 | 1,361 | 14.327 |

[Rider list samples](concert-rows.csv) include each committed scenery change and restart in the Concert profile. The last recorded Concert update before tick 14,400 used 5.301 ms and did not reconfigure the controls. The first two stress intervals took 4.876 and 4.855 ms of main-thread CPU. See the [Concert trace summary](performance.log) and [stress trace summary](stress.log) for the audio and inventory counters.

## Earlier failures

The [Phase 2 matrix](../913a71c/checks.json) blocked on the seven-section album, the stress scene handoff and the Concert switches. The [album recheck](../913a71c/album-recheck.log) passed the original tests with both recovery tests on 26.2. The [remaining stress sample](../a24446c/handoff.json) still failed after preparing the text. The corrected driver separates removal of the old graph from the first render of the new one. [Verification notes](../../../Verification-build10.md) describe each regression and the unchanged limits.

[The first Phase 3 run](../db0fef7/checks.json) exposed [an end-of-ride control stall](../db0fef7/controls.json). Its [six profiles](../db0fef7/profiles.csv) are retained separately. The new note switches between already configured buttons when the occupied footer still has the same height.

The final QA archive contains the subsequent full workflow results. Physical performance, checkout, headphone and haptic judgments remain with Simon.
