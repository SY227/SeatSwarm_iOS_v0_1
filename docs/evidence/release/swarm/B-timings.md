Source [`ebeac54`](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ebeac54e3c85dda09d19d9b7fe26ab94bf7a54b6) · B

## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

| Profile | Capture | Frame p95 | Peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | performance/performance-20261217-213738-9brRUw | 16.667 | 510.968 | 69 | 25 | 68 | 11.463 | 11.463 | 0 | 0.004 | 6661.568 | 370.062 |
| Concert | performance/performance-20261217-215327-lktBA5 | 16.667 | 302.683 | 76 | 20 | 68 | 10.850 | 10.850 | 0 | 0.006 | 7003.056 | 370.750 |
| Concert | performance/performance-20261217-220115-gBerKJ | 16.667 | 237.949 | 17 | 9 | 68 | 2.975 | 2.975 | 0 | 0.008 | 5352.929 | 327.219 |
| Concert | **Worst of three** | 16.667 | 510.968 | 76 | 25 | 68 | 11.463 | 11.463 | 0 | 0.008 | 7003.056 | 370.750 |
| Stress | stress/stress-20261217-213444-la4slN | 16.667 | 377.728 | 190 | 57 | 1368 | 69.533 | 84.841 | 0 | — | 6929.630 | 362.734 |
| Stress | stress/stress-20261217-215000-bZ8hwu | 16.667 | 279.793 | 83 | 48 | 1368 | 72.834 | 77.352 | 0 | — | 4894.054 | 357.922 |
| Stress | stress/stress-20261217-215536-3LCKu2 | 16.667 | 392.891 | 70 | 34 | 1368 | 60.607 | 114.561 | 0 | — | 4776.453 | 356.109 |
| Stress | **Worst of three** | 16.667 | 392.891 | 190 | 57 | 1368 | 72.834 | 114.561 | 0 | — | 6929.630 | 362.734 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | performance/performance-20261217-213738-9brRUw INV-68 frame budget exceeded · performance/performance-20261217-215327-lktBA5 INV-68 frame budget exceeded · performance/performance-20261217-220115-gBerKJ INV-68 frame budget exceeded · stress/stress-20261217-213444-la4slN Stress room exceeded its frame budget. · stress/stress-20261217-215000-bZ8hwu Stress room exceeded its frame budget. · stress/stress-20261217-215536-3LCKu2 Stress room exceeded its frame budget. |
| INV-161 | FAIL | performance/performance-20261217-213738-9brRUw INV-161 invalid named span · performance/performance-20261217-215327-lktBA5 INV-161 invalid named span · performance/performance-20261217-220115-gBerKJ INV-161 invalid named span · stress/stress-20261217-213444-la4slN INV-161 invalid named span · stress/stress-20261217-215000-bZ8hwu INV-161 invalid named span · stress/stress-20261217-215536-3LCKu2 INV-161 invalid named span |
| INV-162 | PASS | Play-time art and all 48 entries |
| INV-163 | FAIL | stress/stress-20261217-213444-la4slN INV-163 audio wait exceeded · stress/stress-20261217-215000-bZ8hwu INV-163 audio wait exceeded · stress/stress-20261217-215536-3LCKu2 INV-163 audio wait exceeded |
| INV-164 | PASS | Selection and layout pairs |
| UI | PASS | List, ring and dispatch spans |
| Data | PASS | Entry duration and peak RSS |
