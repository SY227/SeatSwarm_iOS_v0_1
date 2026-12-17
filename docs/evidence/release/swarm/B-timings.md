Source [`ebeac54`](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ebeac54e3c85dda09d19d9b7fe26ab94bf7a54b6) · B

## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

| Profile | Capture | Frame p95 | Peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Stress | stress/stress-20261217-213444-la4slN | 16.667 | 377.728 | 190 | 57 | 1368 | 69.533 | 84.841 | 0 | — | 6929.630 | 362.734 |
| Stress | stress/stress-20261217-215000-bZ8hwu | 16.667 | 279.793 | 83 | 48 | 1368 | 72.834 | 77.352 | 0 | — | 4894.054 | 357.922 |
| Stress | stress/stress-20261217-215536-3LCKu2 | 16.667 | 392.891 | 70 | 34 | 1368 | 60.607 | 114.561 | 0 | — | 4776.453 | 356.109 |
| Stress | **Worst of three** | 16.667 | 392.891 | 190 | 57 | 1368 | 72.834 | 114.561 | 0 | — | 6929.630 | 362.734 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | stress/stress-20261217-213444-la4slN Stress room exceeded its frame budget. · stress/stress-20261217-215000-bZ8hwu Stress room exceeded its frame budget. · stress/stress-20261217-215536-3LCKu2 Stress room exceeded its frame budget. · Concert 0/3 captures |
| INV-161 | FAIL | stress/stress-20261217-213444-la4slN INV-161 invalid named span · stress/stress-20261217-215000-bZ8hwu INV-161 invalid named span · stress/stress-20261217-215536-3LCKu2 INV-161 invalid named span · Concert 0/3 captures |
| INV-162 | BLOCKED | Concert 0/3 captures |
| INV-163 | FAIL | stress/stress-20261217-213444-la4slN INV-163 audio wait exceeded · stress/stress-20261217-215000-bZ8hwu INV-163 audio wait exceeded · stress/stress-20261217-215536-3LCKu2 INV-163 audio wait exceeded · Concert 0/3 captures |
| INV-164 | PASS | Selection and layout pairs |
| UI | BLOCKED | Concert 0/3 captures |
| Data | BLOCKED | Concert 0/3 captures |
