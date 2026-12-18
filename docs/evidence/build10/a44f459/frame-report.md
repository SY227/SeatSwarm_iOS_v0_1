## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

Wall columns retain the original window. App columns include every CPU interval. Host pauses have wall time over 33 ms and app time at or below 33 ms.

| Profile | Capture | Wall p95 | Wall peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB | App p95 | App peak | App stalls | Host pauses | Longest pause |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | release-profile-performance-1/performance-20261218-014555-XcFCs6 | 16.667 | 951.784 | 23 | 8 | 68 | 13.153 | 13.153 | 0 | 0.011 | 5468.330 | 319.844 | 1.826 | 20.296 | 0 | 23 | 951.784 |
| Concert | release-profile-performance-2/performance-20261218-012556-3JpNKo | 16.667 | 374.287 | 48 | 27 | 68 | 381.875 | 381.875 | 1 | 0.009 | 7369.672 | 321.766 | 2.008 | 33.761 | 1 | 49 | 374.287 |
| Concert | release-profile-performance-3/performance-20261218-013322-Omj5Dz | 16.667 | 321.267 | 43 | 12 | 68 | 15.450 | 15.450 | 0 | 0.009 | 6367.229 | 332.891 | 2.031 | 32.991 | 0 | 43 | 321.267 |
| Concert | **Worst of three** | 16.667 | 951.784 | 48 | 27 | 68 | 381.875 | 381.875 | 1 | 0.011 | 7369.672 | 332.891 | 2.031 | 33.761 | 1 | 49 | 951.784 |
| Stress | release-profile-stress-1/stress-20261218-011853-YOuyeP | 16.667 | 367.693 | 214 | 57 | 1368 | 13.096 | 19.950 | 0 | — | 5874.447 | 321.844 | 2.820 | 31.454 | 0 | 218 | 367.693 |
| Stress | release-profile-stress-2/stress-20261218-011320-frDuaC | 16.667 | 227.395 | 17 | 8 | 1368 | 14.952 | 15.527 | 0 | — | 5431.775 | 320.156 | 1.663 | 17.745 | 0 | 18 | 227.395 |
| Stress | release-profile-stress-3/stress-20261218-010306-AH1Pmb | 16.667 | 338.263 | 83 | 38 | 1368 | 24.476 | 29.377 | 0 | — | 6873.316 | 312.688 | 2.783 | 23.818 | 0 | 84 | 338.263 |
| Stress | **Worst of three** | 16.667 | 367.693 | 214 | 57 | 1368 | 24.476 | 29.377 | 0 | — | 6873.316 | 321.844 | 2.820 | 31.454 | 0 | 218 | 367.693 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | release-profile-performance-2/performance-20261218-012556-3JpNKo INV-173 app work over budget · p95 2.008208 ms, peak 33.761083 ms, 1 frames over 33 ms |
| INV-161 | FAIL | release-profile-performance-2/performance-20261218-012556-3JpNKo INV-173 app work over budget · p95 2.008208 ms, peak 33.761083 ms, 1 frames over 33 ms |
| INV-162 | PASS | Play-time art and all 48 entries |
| INV-163 | FAIL | release-profile-performance-2/performance-20261218-012556-3JpNKo INV-163 audio wait exceeded |
| INV-164 | PASS | Selection and layout pairs |
| INV-173 | FAIL | release-profile-performance-2/performance-20261218-012556-3JpNKo INV-173 app work over budget · p95 2.008208 ms, peak 33.761083 ms, 1 frames over 33 ms |
| INV-175 | PASS | Per-frame phase, tick and main-thread coverage |
| UI | PASS | List, ring and dispatch spans |
| Data | PASS | Entry duration and peak RSS |
