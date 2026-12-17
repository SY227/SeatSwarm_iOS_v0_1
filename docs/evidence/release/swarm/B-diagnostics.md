## B on ebeac54

Each row reports the worst measured frame and the largest single main-thread overlap within it. A named task earns attribution only at 50% coverage or more. Lower percentages leave the cause open. The list column excludes the first entry. Times are in milliseconds. Stress pairs show selections divided by recomputations. A recorded interval of at least 500 ms and an identical cache key are required for any reuse.

| Capture | Over 33 | Unattributed | Peak | Closest task | Coverage | Detail warm-up | Play list | Pool setup | Pairs | Misses | Renders | Players built in play |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| performance-20261217-213738-9brRUw | 69 | 68 | 510.968 | — | 0.00% | — | 27.648 | 6388.808 | — | 0 | 0 | 0 |
| performance-20261217-215327-lktBA5 | 76 | 76 | 302.683 | — | 0.00% | — | 32.785 | 6699.206 | — | 0 | 0 | 0 |
| performance-20261217-220115-gBerKJ | 17 | 17 | 237.949 | — | 0.00% | — | 10.024 | 5126.602 | — | 0 | 0 | 0 |
| stress-20261217-213444-la4slN | 190 | 190 | 377.728 | Stress update | 0.90% | — | — | 6618.670 | 605/605 | 0 | 0 | 0 |
| stress-20261217-215000-bZ8hwu | 83 | 83 | 279.793 | Stress update | 1.55% | — | — | 4655.508 | 605/605 | 0 | 0 | 0 |
| stress-20261217-215536-3LCKu2 | 70 | 70 | 392.891 | — | 0.00% | — | — | 4504.644 | 605/605 | 0 | 0 | 0 |

The digest list identifies the raw simulator files inside the GitHub Actions artifacts.
