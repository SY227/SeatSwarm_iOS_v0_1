Source [`b525ddb`](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/b525ddbb421827fd02982e4afbb23f05a166efd2) · A

## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

| Profile | Capture | Frame p95 | Peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | performance-1/performance-20261217-220150-1ieUj0 | 16.667 | 270.793 | 32 | 24 | 68 | 7.839 | 7.839 | 0 | 0.008 | 5634.550 | 323.484 |
| Concert | performance-2/performance-20261217-222352-mdaiR6 | 16.667 | 5430.111 | 122 | 38 | 67 | 5.514 | 5.514 | 0 | 0.006 | 7587.962 | 330.641 |
| Concert | performance-3/performance-20261217-221026-7HDrsr | 16.667 | 397.008 | 97 | 34 | 68 | 11.784 | 11.784 | 0 | 0.007 | 6328.527 | 320.875 |
| Concert | **Worst of three** | 16.667 | 5430.111 | 122 | 38 | 68 | 11.784 | 11.784 | 0 | 0.008 | 7587.962 | 330.641 |
| Stress | stress-1/stress-20261217-222129-K4Wry8 | 16.667 | 362.048 | 149 | 68 | 1362 | 65.225 | 71.941 | 0 | — | 5170.466 | 316.375 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | performance-1/performance-20261217-220150-1ieUj0 INV-68 frame budget exceeded · performance-2/performance-20261217-222352-mdaiR6 INV-68 frame budget exceeded · performance-3/performance-20261217-221026-7HDrsr INV-68 frame budget exceeded · stress-1/stress-20261217-222129-K4Wry8 Stress room exceeded its frame budget. · Stress 1/3 captures |
| INV-161 | FAIL | performance-1/performance-20261217-220150-1ieUj0 INV-161 unattributed (start, ms) [(534.5, 116.116), (534.616116, 201.937), (534.833333, 210.027), (535.04336, 199.5 · performance-2/performance-20261217-222352-mdaiR6 INV-161 unattributed (start, ms) [(589.173832, 41.574), (614.483333, 46.132), (614.566667, 39.57), (618.75, 43.618) · performance-3/performance-20261217-221026-7HDrsr INV-161 unattributed (start, ms) [(677.166667, 59.752), (677.333333, 53.866), (677.3872, 201.804), (677.65, 397.008 · stress-1/stress-20261217-222129-K4Wry8 INV-161 unattributed (start, ms) [(478.566667, 104.407), (478.671074, 76.594), (478.766667, 297.895), (480.702609,  · Stress 1/3 captures |
| INV-162 | BLOCKED | Stress 1/3 captures |
| INV-163 | FAIL | stress-1/stress-20261217-222129-K4Wry8 INV-163 audio wait exceeded · Stress 1/3 captures |
| INV-164 | BLOCKED | Stress 1/3 captures |
| UI | BLOCKED | Stress 1/3 captures |
| Data | BLOCKED | Stress 1/3 captures |
