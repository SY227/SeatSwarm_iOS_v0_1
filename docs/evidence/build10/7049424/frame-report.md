## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

Wall columns retain the original window. App columns include every CPU interval. Host pauses have wall time over 33 ms and app time at or below 33 ms.

| Profile | Capture | Wall p95 | Wall peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB | App p95 | App peak | App stalls | Host pauses | Longest pause |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | release-profile-performance-1/performance-20261218-070528-GMNUlx | 16.667 | 309.994 | 23 | 9 | 68 | 9.100 | 9.100 | 0 | 0.009 | 5205.249 | 331.641 | 1.607 | 20.233 | 0 | 27 | 309.994 |
| Concert | release-profile-performance-2/performance-20261218-063850-ScCHXh | 16.667 | 267.896 | 29 | 8 | 68 | 10.375 | 10.375 | 0 | 0.006 | 5715.613 | 323.344 | 1.925 | 15.895 | 0 | 29 | 267.896 |
| Concert | release-profile-performance-3/performance-20261218-064821-19rFGp | 16.667 | 449.813 | 47 | 22 | 68 | 1.419 | 1.419 | 0 | 0.025 | 5589.290 | 332.984 | 2.127 | 19.028 | 0 | 47 | 449.813 |
| Concert | **Worst of three** | 16.667 | 449.813 | 47 | 22 | 68 | 10.375 | 10.375 | 0 | 0.025 | 5715.613 | 332.984 | 2.127 | 20.233 | 0 | 47 | 449.813 |
| Stress | release-profile-stress-1/stress-20261218-065824-ebzSWH | 16.667 | 265.450 | 13 | 9 | 1368 | 10.448 | 10.565 | 0 | — | 3990.649 | 334.781 | 1.561 | 10.289 | 0 | 13 | 265.450 |
| Stress | release-profile-stress-2/stress-20261218-070404-X1gebg | 16.667 | 466.666 | 372 | 159 | 1368 | 12.334 | 13.262 | 0 | — | 8025.589 | 328.922 | 2.165 | 14.512 | 0 | 372 | 466.666 |
| Stress | release-profile-stress-3/stress-20261218-065529-qAgjwQ | 16.667 | 326.022 | 51 | 23 | 1368 | 12.222 | 12.341 | 0 | — | 5272.380 | 336.844 | 1.811 | 11.392 | 0 | 51 | 326.022 |
| Stress | **Worst of three** | 16.667 | 466.666 | 372 | 159 | 1368 | 12.334 | 13.262 | 0 | — | 8025.589 | 336.844 | 2.165 | 14.512 | 0 | 372 | 466.666 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | PASS | SpriteKit cadence and D78 simulator budget |
| INV-161 | PASS | Named main-thread coverage |
| INV-162 | PASS | Play-time art and all 48 entries |
| INV-163 | PASS | Cue wait, player pool and landing |
| INV-164 | PASS | Selection and layout pairs |
| INV-173 | PASS | Main-thread p95 ≤ 16.7 ms, peak ≤ 33 ms |
| INV-175 | PASS | Per-frame phase, tick and main-thread coverage |
| UI | PASS | List, ring and dispatch spans |
| Data | PASS | Entry duration and peak RSS |
