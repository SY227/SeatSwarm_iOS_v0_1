## C on ebeac54

Each row reports the worst measured frame and the largest single main-thread overlap within it. A named task earns attribution only at 50% coverage or more. Lower percentages leave the cause open. The list column excludes the first entry. Times are in milliseconds. Stress pairs show selections divided by recomputations. A recorded interval of at least 500 ms and an identical cache key are required for any reuse.

| Capture | Over 33 | Unattributed | Peak | Closest task | Coverage | Detail warm-up | Play list | Pool setup | Pairs | Misses | Renders | Players built in play |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| performance-20261217-212344-fOEULM | 127 | 124 | 1215.682 | — | 0.00% | — | 49.595 | 6513.827 | — | 0 | 0 | 0 |
| performance-20261217-213956-hHnKNO | 79 | 78 | 275.125 | — | 0.00% | — | 12.511 | 5891.651 | — | 0 | 0 | 0 |
| performance-20261217-214724-q0vebe | 29 | 29 | 277.048 | — | 0.00% | — | 9.010 | 6096.696 | — | 0 | 0 | 0 |
| stress-20261217-205047-6YAUSx | 317 | 317 | 505.881 | Stress update | 0.40% | — | — | 7216.590 | 605/605 | 0 | 0 | 0 |
| stress-20261217-210616-zFMOjC | 280 | 280 | 1270.465 | Stress update | 0.40% | — | — | 5916.898 | 602/601 | 0 | 0 | 0 |
| stress-20261217-211204-cetdnV | 262 | 262 | 300.948 | — | 0.00% | — | — | 5748.682 | 605/605 | 0 | 0 | 0 |

The digest list identifies the raw simulator files inside the GitHub Actions artifacts.
