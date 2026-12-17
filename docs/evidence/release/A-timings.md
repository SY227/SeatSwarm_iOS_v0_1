Source [`ebeac54`](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ebeac54e3c85dda09d19d9b7fe26ab94bf7a54b6) · A

## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

| Profile | Capture | Frame p95 | Peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | performance-1/performance-20261217-205702-cWuLyV | 16.667 | 317.045 | 139 | 30 | 68 | 8.646 | 8.646 | 0 | 0.006 | 8378.744 | 313.328 |
| Concert | performance-2/performance-20261217-215616-2TAWe5 | 16.667 | 11983.412 | 34 | 12 | 63 | 14.708 | 14.708 | 0 | 0.010 | 4792.140 | 313.594 |
| Concert | performance-3/performance-20261217-205418-TLb01l | 16.667 | 1933.328 | 95 | 46 | 68 | 9.943 | 9.943 | 0 | 0.010 | 7489.119 | 318.172 |
| Concert | **Worst of three** | 16.667 | 11983.412 | 139 | 46 | 68 | 14.708 | 14.708 | 0 | 0.010 | 8378.744 | 318.172 |
| Stress | stress-1/stress-20261217-210455-yDwhli | 16.667 | 392.090 | 182 | 74 | 1368 | 130.788 | 143.781 | 0 | — | 7195.591 | 328.359 |
| Stress | stress-2/stress-20261217-210805-1QNEDL | 16.667 | 3183.766 | 145 | 47 | 1341 | 62.856 | 92.755 | 0 | — | 6460.989 | 331.562 |
| Stress | stress-3/stress-20261217-204437-X2dVCd | 16.667 | 1084.031 | 36 | 11 | 1359 | 49.573 | 59.020 | 0 | — | 4688.746 | 317.516 |
| Stress | **Worst of three** | 16.667 | 3183.766 | 182 | 74 | 1368 | 130.788 | 143.781 | 0 | — | 7195.591 | 331.562 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | performance-1/performance-20261217-205702-cWuLyV INV-68 frame budget exceeded · performance-2/performance-20261217-215616-2TAWe5 INV-68 frame budget exceeded · performance-3/performance-20261217-205418-TLb01l INV-68 frame budget exceeded · stress-1/stress-20261217-210455-yDwhli Stress room exceeded its frame budget. · stress-2/stress-20261217-210805-1QNEDL Stress room exceeded its frame budget. · stress-3/stress-20261217-204437-X2dVCd Stress room exceeded its frame budget. |
| INV-161 | FAIL | performance-1/performance-20261217-205702-cWuLyV INV-161 unattributed (start, ms) [(765.456774, 38.353), (773.383333, 71.989), (774.85, 115.507), (774.965507, 102.2 · performance-2/performance-20261217-215616-2TAWe5 INV-161 unattributed (start, ms) [(538.999139, 6231.558), (569.116667, 52.438), (569.933333, 207.928), (571.25, 53. · performance-3/performance-20261217-205418-TLb01l INV-161 unattributed (start, ms) [(587.399995, 40.002), (587.55, 34.304), (587.616667, 47.623), (590.35, 106.752),  · stress-1/stress-20261217-210455-yDwhli INV-161 unattributed (start, ms) [(760.98875, 37.606), (762.083333, 42.781), (763.490711, 33.478), (766.116667, 182 · stress-2/stress-20261217-210805-1QNEDL INV-161 unattributed (start, ms) [(681.389463, 42.757), (681.43222, 34.447), (681.9, 3183.766), (685.2, 40.254), (6 · stress-3/stress-20261217-204437-X2dVCd INV-161 unattributed (start, ms) [(457.166667, 71.037), (457.237704, 96.356), (457.366667, 211.707), (457.578374, 3 |
| INV-162 | PASS | Play-time art and all 48 entries |
| INV-163 | FAIL | stress-1/stress-20261217-210455-yDwhli INV-163 audio wait exceeded · stress-2/stress-20261217-210805-1QNEDL INV-163 audio wait exceeded |
| INV-164 | PASS | Selection and layout pairs |
| UI | PASS | List, ring and dispatch spans |
| Data | PASS | Entry duration and peak RSS |
