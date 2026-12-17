## A on ebeac54

Each row reports the worst measured frame and the largest single main-thread overlap within it. A named task earns attribution only at 50% coverage or more. Lower percentages leave the cause open. The list column excludes the first entry. Times are in milliseconds. Stress pairs show selections divided by recomputations. A recorded interval of at least 500 ms and an identical cache key are required for any reuse.

| Capture | Over 33 | Unattributed | Peak | Closest task | Coverage | Detail warm-up | Play list | Pool setup | Pairs | Misses | Renders | Players built in play |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| performance-20261217-205702-cWuLyV | 139 | 136 | 317.045 | — | 0.00% | — | 21.332 | 8088.461 | — | 0 | 0 | 0 |
| performance-20261217-215616-2TAWe5 | 34 | 32 | 11983.412 | Frame update | 91.67% | — | 11.116 | 4450.858 | — | 0 | 0 | 0 |
| performance-20261217-205418-TLb01l | 95 | 94 | 1933.328 | Rule note | 99.11% | — | 16.132 | 7204.537 | — | 0 | 0 | 0 |
| stress-20261217-210455-yDwhli | 182 | 182 | 392.090 | Stress update | 1.38% | — | — | 6875.494 | 605/605 | 0 | 0 | 0 |
| stress-20261217-210805-1QNEDL | 145 | 145 | 3183.766 | Stress update | 0.10% | — | — | 6237.840 | 598/597 | 0 | 0 | 0 |
| stress-20261217-204437-X2dVCd | 36 | 36 | 1084.031 | Stress update | 1.28% | — | — | 4433.415 | 603/601 | 0 | 0 | 0 |

The digest list identifies the raw simulator files inside the GitHub Actions artifacts.
