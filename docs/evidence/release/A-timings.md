## Simulator profiles

Times are in milliseconds. Each worst row shows the maximum of each column across all three runs.

| Profile | Capture | Frame p95 | Peak | Over 33 | Worst/min | Cues | Wait p99 | Wait max | Dropped | Land max | Entry | Peak MiB |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Concert | performance-3/performance-20261217-205418-TLb01l | 16.667 | 1933.328 | 95 | 46 | 68 | 9.943 | 9.943 | 0 | 0.010 | 7489.119 | 318.172 |
| Stress | stress-3/stress-20261217-204437-X2dVCd | 16.667 | 1084.031 | 36 | 11 | 1359 | 49.573 | 59.020 | 0 | — | 4688.746 | 317.516 |

| Check | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | performance-3/performance-20261217-205418-TLb01l INV-68 frame budget exceeded · stress-3/stress-20261217-204437-X2dVCd Stress room exceeded its frame budget. · Concert 1/3 captures · Stress 1/3 captures |
| INV-161 | FAIL | performance-3/performance-20261217-205418-TLb01l INV-161 unattributed (start, ms) [(587.399995, 40.002), (587.55, 34.304), (587.616667, 47.623), (590.35, 106.752),  · stress-3/stress-20261217-204437-X2dVCd INV-161 unattributed (start, ms) [(457.166667, 71.037), (457.237704, 96.356), (457.366667, 211.707), (457.578374, 3 · Concert 1/3 captures · Stress 1/3 captures |
| INV-162 | BLOCKED | Concert 1/3 captures · Stress 1/3 captures |
| INV-163 | BLOCKED | Concert 1/3 captures · Stress 1/3 captures |
| INV-164 | BLOCKED | Stress 1/3 captures |
| UI | BLOCKED | Concert 1/3 captures · Stress 1/3 captures |
| Data | BLOCKED | Concert 1/3 captures · Stress 1/3 captures |
