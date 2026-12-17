# Native measurements by source revision

Every group uses its own six simulator runs. A missing measurement stays open. Each source link points to the checked-out code. The test name opens the original Actions run, including failed jobs.

| Source | Actions run | Measurements |
| --- | --- | --- |
| [ebeac54](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ebeac54e3c85dda09d19d9b7fe26ab94bf7a54b6) | [Three rendering variants](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50149485236) | [Timings](A-timings.md) · [Attribution](A-diagnostics.md) · [Replays](A-replays.md) · [Cues](audio/) |
| [b525ddb](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/b525ddbb421827fd02982e4afbb23f05a166efd2) | [Detail warm-up and cold checkout](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50159238939) | [Timings](followup/A-timings.md) · [Attribution](followup/A-diagnostics.md) · [Replays](followup/A-replays.md) · [Cues](followup/audio/) |
| [4287ece](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/4287ece1f405dec6715b8a71eb7517a30e6c9f7b) | [Player reuse and full timing audit](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50160941842) | Awaiting captures |
| [269ca8d](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/269ca8d35ee4262294d053dc55ecf50a3034b602) | [Isolated StoreKit host](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50169560560) | Awaiting captures |

## Worst of three

Each column is the worst observation across three uninterrupted five-minute profiles of the same kind. Time is in milliseconds, memory in MiB. The concert check uses five fixed windows. The stress check uses a rolling minute. The landing column measures request timing at the game boundary. The listening worksheet covers audible synchronization.

| Source | Scene | p95 | Peak | Over 33 | Worst/min | Cue p99 | Cue max | Drops | Land | Entry | Peak MiB |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| ebeac54 | Concert | 16.667 | 11983.412 | 139 | 46 | 14.708 | 14.708 | 0 | 0.010 | 8378.744 | 318.172 |
| ebeac54 | Stress | 16.667 | 3183.766 | 182 | 74 | 130.788 | 143.781 | 0 | — | 7195.591 | 331.562 |

## Replay launches

The time shown is the maximum across 40 stamp readings for each configuration. The CPU column measures landing effects dispatch. The count is the number of launches whose larger CPU reading exceeded 500 µs. StoreKit and frame checks do not inherit a replay pass.

| Source | INV-165 | Debug | Release | Debug CPU | Release CPU |
| --- | --- | --- | --- | --- | --- |
| [ebeac54](A-replays.md) | PASS | 20/20 · 1.95 ms | 20/20 · 0.30 ms | 1054.42 µs · 5 over | 253.54 µs · 0 over |
| [b525ddb](followup/A-replays.md) | PASS | 20/20 · 0.90 ms | 20/20 · 0.10 ms | 246.71 µs · 0 over | 85.54 µs · 0 over |

## StoreKit

Every required row covers three isolated refund tests, three isolated owned-restore tests and three full hosted suites. A tenth invocation tests cold cancellation. The 26.5 sentinel checks the exact configuration failure before purchase. The first source group includes repaired parsing of interleaved logging. The original Actions status is preserved.

| Source | iOS | Xcode | Required | Full suites | Cold | Outcome |
| --- | --- | --- | --- | --- | --- | --- |
| [ebeac54](storekit/26.2/observations.csv) | 26.2 | 26.2 | 9/9 | 15/15 · 15/15 · 15/15 | PASS | PASS |
| [ebeac54](storekit/newest/observations.csv) | 27.2 | 27.2 | 9/9 | 15/15 · 15/15 · 15/15 | FAIL | FAIL |
| [ebeac54](storekit/26.5/observations.csv) | 26.5 | 26.6 | 10/10 setup failures | No purchase credit | FB22237318 | Signature confirmed |
| [b525ddb](followup/storekit/newest/observations.csv) | 27.2 | 27.2 | 8/9 | 15/15 · 15/15 · 14/15 | FAIL | FAIL |
