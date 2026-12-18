## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

Wall columns retain the original window. App columns include every CPU interval. Host pauses have wall time over 33 ms and app time at or below 33 ms.

| Profile | Capture | Wall p95 | Wall peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB | App p95 | App peak | App stalls | Host pauses | Longest pause |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | release-profile-performance-1/performance-20261218-055056-GDhyuo | 16.667 | 399.871 | 46 | 18 | 68 | 11.085 | 11.085 | 0 | 0.004 | 6503.560 | 320.609 | 2.084 | 21.838 | 0 | 46 | 399.871 |
| Concert | release-profile-performance-2/performance-20261218-051156-JllEuU | 16.667 | 474.591 | 33 | 10 | 68 | 10.246 | 10.246 | 0 | 0.005 | 5181.418 | 328.141 | 2.049 | 23.828 | 0 | 33 | 474.591 |
| Concert | release-profile-performance-3/performance-20261218-054902-7t0V2Y | 16.667 | 1543.948 | 36 | 18 | 68 | 10.475 | 10.475 | 0 | 0.005 | 4627.018 | 322.469 | 1.658 | 23.804 | 0 | 36 | 1543.948 |
| Concert | **Worst of three** | 16.667 | 1543.948 | 46 | 18 | 68 | 11.085 | 11.085 | 0 | 0.005 | 6503.560 | 328.141 | 2.084 | 23.828 | 0 | 46 | 1543.948 |
| Stress | release-profile-stress-1/stress-20261218-053339-aKrCCZ | 16.667 | 327.998 | 37 | 12 | 1368 | 12.711 | 13.494 | 0 | — | 5974.409 | 333.062 | 1.792 | 23.076 | 0 | 37 | 327.998 |
| Stress | release-profile-stress-2/stress-20261218-060346-71AipW | 16.667 | 404.980 | 49 | 20 | 1368 | 13.376 | 68.386 | 0 | — | 15359.850 | 323.562 | 1.875 | 22.301 | 0 | 54 | 404.980 |
| Stress | release-profile-stress-3/stress-20261218-054852-wDNioB | 16.667 | 624.859 | 341 | 157 | 1368 | 13.567 | 16.360 | 0 | — | 6890.550 | 321.297 | 2.348 | 22.938 | 0 | 344 | 624.859 |
| Stress | **Worst of three** | 16.667 | 624.859 | 341 | 157 | 1368 | 13.567 | 68.386 | 0 | — | 15359.850 | 333.062 | 2.348 | 23.076 | 0 | 344 | 624.859 |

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
