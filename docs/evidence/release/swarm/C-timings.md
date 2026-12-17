Source [`ebeac54`](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ebeac54e3c85dda09d19d9b7fe26ab94bf7a54b6) · C

## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

| Profile | Capture | Frame p95 | Peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | performance/performance-20261217-212344-fOEULM | 16.667 | 1215.682 | 127 | 48 | 68 | 9.651 | 9.651 | 0 | 0.004 | 6796.862 | 343.266 |
| Concert | performance/performance-20261217-213956-hHnKNO | 16.667 | 275.125 | 79 | 27 | 68 | 8.864 | 8.864 | 0 | 0.006 | 6137.217 | 331.984 |
| Concert | performance/performance-20261217-214724-q0vebe | 16.667 | 277.048 | 29 | 15 | 68 | 5.619 | 5.619 | 0 | 0.003 | 6372.710 | 321.922 |
| Concert | **Worst of three** | 16.667 | 1215.682 | 127 | 48 | 68 | 9.651 | 9.651 | 0 | 0.006 | 6796.862 | 343.266 |
| Stress | stress/stress-20261217-205047-6YAUSx | 16.667 | 505.881 | 317 | 90 | 1362 | 76.394 | 78.461 | 0 | — | 7602.217 | 347.203 |
| Stress | stress/stress-20261217-210616-zFMOjC | 16.667 | 1270.465 | 280 | 67 | 1359 | 78.039 | 135.365 | 0 | — | 6173.179 | 347.453 |
| Stress | stress/stress-20261217-211204-cetdnV | 16.667 | 300.948 | 262 | 62 | 1362 | 70.940 | 76.297 | 0 | — | 5982.389 | 327.859 |
| Stress | **Worst of three** | 16.667 | 1270.465 | 317 | 90 | 1362 | 78.039 | 135.365 | 0 | — | 7602.217 | 347.453 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | performance/performance-20261217-212344-fOEULM INV-68 frame budget exceeded · performance/performance-20261217-213956-hHnKNO INV-68 frame budget exceeded · performance/performance-20261217-214724-q0vebe INV-68 frame budget exceeded · stress/stress-20261217-205047-6YAUSx Stress room exceeded its frame budget. · stress/stress-20261217-210616-zFMOjC Stress room exceeded its frame budget. · stress/stress-20261217-211204-cetdnV Stress room exceeded its frame budget. |
| INV-161 | FAIL | performance/performance-20261217-212344-fOEULM INV-161 unattributed (start, ms) [(675.084259, 45.516), (675.466667, 62.887), (678.633333, 65.905), (678.699238, 43 · performance/performance-20261217-213956-hHnKNO INV-161 unattributed (start, ms) [(1137.348048, 34.866), (1138.266667, 74.969), (1138.45, 80.919), (1139.783333, 39 · performance/performance-20261217-214724-q0vebe INV-161 unattributed (start, ms) [(1591.533333, 33.333), (1595.716667, 125.671), (1595.883333, 277.048), (1596.1603 · stress/stress-20261217-205047-6YAUSx INV-161 unattributed (start, ms) [(771.883333, 60.047), (771.983333, 56.663), (772.083333, 45.332), (772.166667, 34 · stress/stress-20261217-210616-zFMOjC INV-161 unattributed (start, ms) [(1116.483333, 45.31), (1116.676695, 34.829), (1117.516667, 33.333), (1118.516667, · stress/stress-20261217-211204-cetdnV INV-161 unattributed (start, ms) [(1482.616667, 38.908), (1483.6, 68.404), (1485.65, 51.951), (1486.7, 54.719), (14 |
| INV-162 | PASS | Play-time art and all 48 entries |
| INV-163 | FAIL | stress/stress-20261217-205047-6YAUSx INV-163 audio wait exceeded · stress/stress-20261217-210616-zFMOjC INV-163 audio wait exceeded · stress/stress-20261217-211204-cetdnV INV-163 audio wait exceeded |
| INV-164 | PASS | Selection and layout pairs |
| UI | FAIL | performance/performance-20261217-212344-fOEULM Main thread regression · list |
| Data | PASS | Entry duration and peak RSS |
