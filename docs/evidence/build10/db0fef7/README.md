# Superseded Phase 3 preflight

[Source c5c8cc3](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/c5c8cc3bfef7cf0c739d2aeae542a89927632efa) preceded the first Phase 3 gallery. The subsequent release run failed the [end-of-ride sample](controls.json). [Focused jobs](preflight.json) ran before import. The [old gallery check](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50266131063/job/155038830471) rejected the out-of-date fingerprint. The new [manifest](manifest.json) records all 13 Release JPEGs. The only changes allowed at import are captures, verification evidence and SHA256SUMS.

## Candidate checks

[Swift 6.0.3](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50266131063/job/155038830653) ran 217 tests. The [source transcript](source.log) includes 1,008 verified Rush waves, 120 Remix bot runs, the pacing comparison, motion observations, six haptic events, keepsake placements and the audio scenarios. The [native compiler](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50266131063/job/155038830088) checked Debug and Arcade. The [simulator tour](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50266131063/job/155038830510) produced 27 Debug and 27 Release views. The [layout job](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50266131063/job/155038830226) recorded the two departure menus at four widths, 16 standard and 16 additional live views and 12 postcards and endings. The [offline check](views.log) repeated the layout assertions.

## Targeted five-minute profiles

Times in milliseconds. CPU includes the interval between callbacks. The simulator reports long wall intervals separately. These two samples are additional preflight evidence. The full run requires six fresh recordings against the gallery commit.

| Scene | Samples | CPU p95 | CPU peak | Host pauses | Longest pause | Cues | Cue max |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Concert](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50266131063/job/155038830287) | 18,011 | 1.801 | 18.149 | 20 | 348.157 | 68 | 1.640 |
| [Stress](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50266131063/job/155038830370) | 18,641 | 1.558 | 16.705 | 25 | 173.214 | 1,368 | 11.255 |

[Rider list samples](concert-rows.csv) include each committed scenery change and restart in the Concert profile. The first two stress intervals took 16.705 and 2.041 ms of main-thread CPU. See the [Concert trace summary](performance.log) and [stress trace summary](stress.log) for the audio and inventory counters.

## Earlier failures

The [Phase 2 matrix](../913a71c/checks.json) blocked on the seven-section album, the stress scene handoff and the Concert switches. The [album recheck](../913a71c/album-recheck.log) passed the original tests with both recovery tests on 26.2. The [remaining stress sample](../a24446c/handoff.json) still failed after preparing the text. The corrected driver separates removal of the old graph from the first render of the new one. [Verification notes](../../../Verification-build10.md) describe each regression and the unchanged limits.

The final QA archive contains the subsequent full workflow results. Physical performance, checkout, headphone and haptic judgments remain with Simon.

## Full run on db0fef7

The [full matrix](checks.json) passed 26 of 29 jobs. Two Concert profiles failed and therefore blocked the aggregate. The [six measured runs](profiles.csv) preserve both the 62.936 ms control switch and the [33.924 ms return to the list](list-return.json). No stress profile exceeded the CPU limit. [26.2](store-26.2.csv) and [27.2](store-27.2.csv) each passed nine scheduled runs and the cold launch. [26.5](store-26.5.csv) reported ten pre-purchase FB22237318 setup failures. Only the two blocking runtimes count as evidence of settlement.
