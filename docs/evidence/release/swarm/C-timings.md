Source [`ebeac54`](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ebeac54e3c85dda09d19d9b7fe26ab94bf7a54b6) · C

## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

| Profile | Capture | Frame p95 | Peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Stress | stress/stress-20261217-205047-6YAUSx | 16.667 | 505.881 | 317 | 90 | 1362 | 76.394 | 78.461 | 0 | — | 7602.217 | 347.203 |
| Stress | stress/stress-20261217-210616-zFMOjC | 16.667 | 1270.465 | 280 | 67 | 1359 | 78.039 | 135.365 | 0 | — | 6173.179 | 347.453 |
| Stress | stress/stress-20261217-211204-cetdnV | 16.667 | 300.948 | 262 | 62 | 1362 | 70.940 | 76.297 | 0 | — | 5982.389 | 327.859 |
| Stress | **Worst of three** | 16.667 | 1270.465 | 317 | 90 | 1362 | 78.039 | 135.365 | 0 | — | 7602.217 | 347.453 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | stress/stress-20261217-205047-6YAUSx Stress room exceeded its frame budget. · stress/stress-20261217-210616-zFMOjC Stress room exceeded its frame budget. · stress/stress-20261217-211204-cetdnV Stress room exceeded its frame budget. · Concert 0/3 captures |
| INV-161 | FAIL | stress/stress-20261217-205047-6YAUSx INV-161 unattributed (start, ms) [(771.883333, 60.047), (771.983333, 56.663), (772.083333, 45.332), (772.166667, 34 · stress/stress-20261217-210616-zFMOjC INV-161 unattributed (start, ms) [(1116.483333, 45.31), (1116.676695, 34.829), (1117.516667, 33.333), (1118.516667, · stress/stress-20261217-211204-cetdnV INV-161 unattributed (start, ms) [(1482.616667, 38.908), (1483.6, 68.404), (1485.65, 51.951), (1486.7, 54.719), (14 · Concert 0/3 captures |
| INV-162 | BLOCKED | Concert 0/3 captures |
| INV-163 | FAIL | stress/stress-20261217-205047-6YAUSx INV-163 audio wait exceeded · stress/stress-20261217-210616-zFMOjC INV-163 audio wait exceeded · stress/stress-20261217-211204-cetdnV INV-163 audio wait exceeded · Concert 0/3 captures |
| INV-164 | PASS | Selection and layout pairs |
| UI | BLOCKED | Concert 0/3 captures |
| Data | BLOCKED | Concert 0/3 captures |
