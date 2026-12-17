## C on ebeac54

Each row reports the worst measured frame and the largest single main-thread overlap within it. A named task earns attribution only at 50% coverage or more. Lower percentages leave the cause open. The list column excludes the first entry. Times are in milliseconds. Stress pairs show selections divided by recomputations. A recorded interval of at least 500 ms and an identical cache key are required for any reuse.

| Capture | Over 33 | Unattributed | Peak | Closest task | Coverage | Detail warm-up | Play list | Pool setup | Pairs | Misses | Renders | Players built in play |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| stress-20261217-205047-6YAUSx | 317 | 317 | 505.881 | Stress update | 0.40% | — | — | 7216.590 | 605/605 | 0 | 0 | 0 |
| stress-20261217-210616-zFMOjC | 280 | 280 | 1270.465 | Stress update | 0.40% | — | — | 5916.898 | 602/601 | 0 | 0 | 0 |
| stress-20261217-211204-cetdnV | 262 | 262 | 300.948 | — | 0.00% | — | — | 5748.682 | 605/605 | 0 | 0 | 0 |

The digest list identifies the raw simulator files inside the GitHub Actions artifacts.
