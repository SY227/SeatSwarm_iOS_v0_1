## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

Wall columns retain the original window. App columns include every CPU interval. Host pauses have wall time over 33 ms and app time at or below 33 ms.

| Profile | Capture | Wall p95 | Wall peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB | App p95 | App peak | App stalls | Host pauses | Longest pause |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | release-profile-performance-1/performance-20261218-024955-a2Vd40 | 16.667 | 323.364 | 57 | 30 | 68 | 2.007 | 2.007 | 0 | 0.006 | 7047.402 | 317.422 | 2.196 | 38.909 | 1 | 56 | 323.364 |
| Concert | release-profile-performance-2/performance-20261218-022828-IuzovD | 16.667 | 241.340 | 56 | 16 | 68 | 11.443 | 11.443 | 0 | 0.012 | 4885.669 | 322.469 | 2.069 | 30.809 | 0 | 57 | 241.340 |
| Concert | release-profile-performance-3/performance-20261218-031205-jPwPwu | 16.667 | 382.670 | 103 | 38 | 68 | 2.555 | 2.555 | 0 | 0.004 | 6134.824 | 326.000 | 2.222 | 36.347 | 1 | 102 | 382.670 |
| Concert | **Worst of three** | 16.667 | 382.670 | 103 | 38 | 68 | 11.443 | 11.443 | 0 | 0.012 | 7047.402 | 326.000 | 2.222 | 38.909 | 1 | 102 | 382.670 |
| Stress | release-profile-stress-1/stress-20261218-022829-AoxY7g | 16.667 | 363.345 | 259 | 73 | 1368 | 11.122 | 11.333 | 0 | — | 6187.335 | 336.359 | 3.701 | 31.268 | 0 | 261 | 363.345 |
| Stress | release-profile-stress-2/stress-20261218-030323-tmsI8O | 16.667 | 839.095 | 25 | 11 | 1361 | 8.654 | 11.532 | 0 | — | 4606.754 | 320.734 | 1.667 | 25.255 | 0 | 26 | 839.095 |
| Stress | release-profile-stress-3/stress-20261218-025006-Z1ZUZZ | 16.667 | 421.653 | 99 | 48 | 1368 | 10.953 | 11.581 | 0 | — | 4850.296 | 334.297 | 2.426 | 25.627 | 0 | 99 | 421.653 |
| Stress | **Worst of three** | 16.667 | 839.095 | 259 | 73 | 1368 | 11.122 | 11.581 | 0 | — | 6187.335 | 336.359 | 3.701 | 31.268 | 0 | 261 | 839.095 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | release-profile-performance-1/performance-20261218-024955-a2Vd40 INV-173 app work over budget · p95 2.195500 ms, peak 38.909083 ms, 1 frames over 33 ms · release-profile-performance-3/performance-20261218-031205-jPwPwu INV-173 app work over budget · p95 2.221584 ms, peak 36.346917 ms, 1 frames over 33 ms |
| INV-161 | FAIL | release-profile-performance-1/performance-20261218-024955-a2Vd40 INV-173 app work over budget · p95 2.195500 ms, peak 38.909083 ms, 1 frames over 33 ms · release-profile-performance-3/performance-20261218-031205-jPwPwu INV-173 app work over budget · p95 2.221584 ms, peak 36.346917 ms, 1 frames over 33 ms |
| INV-162 | PASS | Play-time art and all 48 entries |
| INV-163 | PASS | Cue wait, player pool and landing |
| INV-164 | PASS | Selection and layout pairs |
| INV-173 | FAIL | release-profile-performance-1/performance-20261218-024955-a2Vd40 INV-173 app work over budget · p95 2.195500 ms, peak 38.909083 ms, 1 frames over 33 ms · release-profile-performance-3/performance-20261218-031205-jPwPwu INV-173 app work over budget · p95 2.221584 ms, peak 36.346917 ms, 1 frames over 33 ms |
| INV-175 | PASS | Per-frame phase, tick and main-thread coverage |
| UI | FAIL | release-profile-performance-3/performance-20261218-031205-jPwPwu Main thread regression · audio |
| Data | PASS | Entry duration and peak RSS |
