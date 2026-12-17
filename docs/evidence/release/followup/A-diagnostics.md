## A on b525ddb

Each row reports the worst measured frame and the largest single main-thread overlap within it. A named task earns attribution only at 50% coverage or more. Lower percentages leave the cause open. The list column excludes the first entry. Times are in milliseconds. Stress pairs show selections divided by recomputations. A recorded interval of at least 500 ms and an identical cache key are required for any reuse.

| Capture | Over 33 | Unattributed | Peak | Closest task | Coverage | Detail warm-up | Play list | Pool setup | Pairs | Misses | Renders | Players built in play |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| performance-20261217-220150-1ieUj0 | 32 | 31 | 270.793 | — | 0.00% | 29.689 | 16.973 | 5429.629 | — | 0 | 0 | 0 |
| performance-20261217-222352-mdaiR6 | 122 | 120 | 5430.111 | Frame update | 83.23% | 57.929 | 32.382 | 7245.990 | — | 0 | 0 | 0 |
| performance-20261217-221026-7HDrsr | 97 | 97 | 397.008 | Frame update | 1.04% | 48.622 | 32.535 | 6101.301 | — | 0 | 0 | 0 |
| stress-20261217-222129-K4Wry8 | 149 | 148 | 362.048 | Stress update | 0.90% | 51.026 | — | 4931.604 | 605/605 | 0 | 0 | 0 |

The digest list identifies the raw simulator files inside the GitHub Actions artifacts.
