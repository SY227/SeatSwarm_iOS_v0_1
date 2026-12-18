## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

Wall columns retain the original window. App columns include every CPU interval. Host pauses have wall time over 33 ms and app time at or below 33 ms.

| Profile | Capture | Wall p95 | Wall peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB | App p95 | App peak | App stalls | Host pauses | Longest pause |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | release-profile-performance-1/performance-20261218-042941-4vhxRJ | 16.667 | 251.105 | 21 | 14 | 68 | 4.241 | 4.241 | 0 | 0.003 | 4402.730 | 321.797 | 1.671 | 31.941 | 0 | 21 | 251.105 |
| Concert | release-profile-performance-2/performance-20261218-035642-seyCeb | 16.667 | 455.939 | 42 | 15 | 68 | 10.702 | 10.702 | 0 | 0.005 | 6544.808 | 330.797 | 1.944 | 31.889 | 0 | 42 | 455.939 |
| Concert | release-profile-performance-3/performance-20261218-041141-TpiPTV | 16.667 | 394.043 | 40 | 17 | 68 | 11.066 | 11.066 | 0 | 0.005 | 5902.201 | 321.141 | 2.131 | 32.440 | 0 | 40 | 394.043 |
| Concert | **Worst of three** | 16.667 | 455.939 | 42 | 17 | 68 | 11.066 | 11.066 | 0 | 0.005 | 6544.808 | 330.797 | 2.131 | 32.440 | 0 | 42 | 455.939 |
| Stress | release-profile-stress-1/stress-20261218-035636-GSx9YW | 16.667 | 358.572 | 85 | 29 | 1360 | 11.445 | 12.784 | 0 | — | 5410.127 | 329.375 | 2.671 | 24.984 | 0 | 86 | 358.572 |
| Stress | release-profile-stress-2/stress-20261218-041544-BEg9g3 | 16.667 | 287.493 | 37 | 20 | 1361 | 12.225 | 56.127 | 0 | — | 5844.700 | 325.969 | 1.998 | 24.368 | 0 | 38 | 287.493 |
| Stress | release-profile-stress-3/stress-20261218-041847-eOwjZO | 16.667 | 412.616 | 185 | 62 | 1368 | 11.743 | 11.877 | 0 | — | 6393.140 | 320.750 | 3.328 | 41.300 | 1 | 185 | 412.616 |
| Stress | **Worst of three** | 16.667 | 412.616 | 185 | 62 | 1368 | 12.225 | 56.127 | 0 | — | 6393.140 | 329.375 | 3.328 | 41.300 | 1 | 185 | 412.616 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | release-profile-stress-3/stress-20261218-041847-eOwjZO INV-173 app work over budget · p95 3.328167 ms, peak 41.300000 ms, 1 frames over 33 ms |
| INV-161 | FAIL | release-profile-stress-3/stress-20261218-041847-eOwjZO INV-173 app work over budget · p95 3.328167 ms, peak 41.300000 ms, 1 frames over 33 ms |
| INV-162 | PASS | Play-time art and all 48 entries |
| INV-163 | PASS | Cue wait, player pool and landing |
| INV-164 | PASS | Selection and layout pairs |
| INV-173 | FAIL | release-profile-stress-3/stress-20261218-041847-eOwjZO INV-173 app work over budget · p95 3.328167 ms, peak 41.300000 ms, 1 frames over 33 ms |
| INV-175 | PASS | Per-frame phase, tick and main-thread coverage |
| UI | PASS | List, ring and dispatch spans |
| Data | PASS | Entry duration and peak RSS |
