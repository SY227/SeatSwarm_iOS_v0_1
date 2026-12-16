# Stage swarm

Stage count 8 × 500 complete sessions = 4000 simulations. Each stage uses 2 guard configurations × 5 personas × 50 seeds (227–276).

All runs use the systemic exterior and the default V1 coyote time and input buffering. Each row reports median happy time as a percentage. S2 requires no structural, latency, stall or solver findings, idle ≤30%, greedy ≥20 percentage points above random, at least 95% timely min-swap recoveries, griefer at or below both informed medians, greedy cycles ≤1% and p99 step CPU ≤1 ms.

| Stage | Guard | Seconds | Random | Greedy | Min-swap | Idle | Griefer | S2 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| 1 · bus | On | 150 | 33.33 | 88.26 | 87.96 | 0.00 | 39.32 | Pass |
| 1 · bus | Off | 150 | 0.00 | 88.26 | 87.96 | 0.00 | 0.00 | Pass |
| 2 · bus | On | 144 | 16.67 | 89.63 | 90.00 | 0.00 | 33.96 | Pass |
| 2 · bus | Off | 144 | 0.00 | 89.63 | 90.00 | 0.00 | 0.00 | Pass |
| 3 · bus | On | 161 | 0.00 | 87.55 | 87.34 | 0.00 | 15.43 | Pass |
| 3 · bus | Off | 161 | 0.00 | 87.55 | 87.34 | 0.00 | 0.00 | Pass |
| 4 · bus | On | 154 | 14.75 | 50.50 | 72.94 | 0.00 | 22.07 | Pass |
| 4 · bus | Off | 154 | 0.00 | 50.50 | 72.94 | 0.00 | 0.00 | Pass |
| 5 · bus | On | 147 | 0.00 | 79.17 | 77.56 | 0.00 | 13.02 | Pass |
| 5 · bus | Off | 147 | 0.00 | 79.17 | 77.56 | 0.00 | 0.00 | Pass |
| 6 · bus | On | 168 | 0.00 | 54.08 | 85.02 | 0.00 | 8.55 | Pass |
| 6 · bus | Off | 168 | 0.00 | 60.84 | 85.02 | 0.00 | 0.00 | Pass |
| 7 · bus | On | 160 | 0.00 | 66.91 | 73.68 | 0.00 | 10.22 | Pass |
| 7 · bus | Off | 160 | 0.00 | 66.91 | 73.68 | 0.00 | 0.00 | Pass |
| 8 · bus | On | 180 | 0.00 | 41.79 | 84.64 | 0.00 | 11.18 | Pass |
| 8 · bus | Off | 180 | 0.00 | 41.79 | 84.64 | 0.00 | 0.00 | Pass |

## Pacing

G is greedy. M is min-swap. Recovery is the median wait for happiness among successful returns before the next change and within 30 seconds, including the start. A room that stays happy needs no time to recover. Rates are median commits per minute. Friction is cancellations, retargets and rejections per queued swap. A dash means no opportunities. The 4–12 swaps per minute pacing target guides playtesting.

CPU is the largest persona p99 in microseconds sampled every 64 ticks on the simulation thread. This excludes bot planning, solver checks and drawing.

| Stage | Guard | G recovery | G rate | G friction | M recovery | M rate | M friction | CPU µs |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 · bus | On | 2.33 s | 2.40 | 0.00% | 2.66 s | 2.80 | 0.00% | 6.39 |
| 1 · bus | Off | 2.33 s | 2.40 | 0.00% | 2.66 s | 2.80 | 0.00% | 7.76 |
| 2 · bus | On | 2.56 s | 2.50 | 0.00% | 2.34 s | 2.50 | 0.00% | 9.36 |
| 2 · bus | Off | 2.56 s | 2.50 | 0.00% | 2.34 s | 2.50 | 0.00% | 10.91 |
| 3 · bus | On | 2.52 s | 2.98 | 0.00% | 2.53 s | 2.98 | 0.00% | 9.45 |
| 3 · bus | Off | 2.52 s | 2.98 | 0.00% | 2.53 s | 2.98 | 0.00% | 10.69 |
| 4 · bus | On | 2.57 s | 2.73 | 0.00% | 5.92 s | 5.45 | 0.00% | 10.92 |
| 4 · bus | Off | 2.57 s | 2.73 | 0.00% | 5.92 s | 5.45 | 0.00% | 6.94 |
| 5 · bus | On | 5.28 s | 4.29 | 0.00% | 5.62 s | 4.49 | 0.00% | 10.07 |
| 5 · bus | Off | 5.28 s | 4.29 | 0.00% | 5.62 s | 4.49 | 0.00% | 10.81 |
| 6 · bus | On | 2.00 s | 2.86 | 0.00% | 2.48 s | 3.21 | 0.00% | 10.44 |
| 6 · bus | Off | 4.72 s | 3.93 | 0.00% | 2.48 s | 3.21 | 0.00% | 8.72 |
| 7 · bus | On | 2.65 s | 3.75 | 0.00% | 5.81 s | 5.25 | 0.00% | 10.24 |
| 7 · bus | Off | 2.65 s | 3.75 | 0.00% | 5.81 s | 5.25 | 0.00% | 8.39 |
| 8 · bus | On | 0.70 s | 2.33 | 0.00% | 2.47 s | 3.33 | 0.00% | 9.44 |
| 8 · bus | Off | 0.70 s | 2.33 | 0.00% | 2.47 s | 3.33 | 0.00% | 9.10 |

## Solver certificates

The first seed’s sequence counts committed swaps to happiness at the start and after each change. A zero means the room was already happy. The certificate counts successful intervals over all min-swap seeds. Every move uses the input queue and must complete before the next change or stage end.

For all five personas the solver looks for an improvement within three legal exchanges at the first settled unhappy position after a change, commit or undo. These checks cover the positions visited in this run. Blocks include overdue work, no legal moves or no route to improvement. Faults count sessions with invariant or release latency violations. Reproduction logs for failures go to `replays/seeds/`.

| Stage | Guard | Swaps by interval | Certified | Probes | Blocks | Faults |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| 1 · bus | On | 1 · 2 · 1 · 1 · 1 · 1 | 300/300 | 3751 | 0 | 0 |
| 1 · bus | Off | 1 · 2 · 1 · 1 · 1 · 1 | 300/300 | 7388 | 0 | 0 |
| 2 · bus | On | 1 · 1 · 1 · 1 · 1 · 1 | 300/300 | 4061 | 0 | 0 |
| 2 · bus | Off | 1 · 1 · 1 · 1 · 1 · 1 | 300/300 | 7145 | 0 | 0 |
| 3 · bus | On | 2 · 1 · 1 · 1 · 1 · 1 · 1 | 350/350 | 5463 | 0 | 0 |
| 3 · bus | Off | 2 · 1 · 1 · 1 · 1 · 1 · 1 | 350/350 | 8184 | 0 | 0 |
| 4 · bus | On | 1 · 3 · 2 · 2 · 2 · 2 · 2 | 350/350 | 4988 | 0 | 0 |
| 4 · bus | Off | 1 · 3 · 2 · 2 · 2 · 2 · 2 | 350/350 | 8320 | 0 | 0 |
| 5 · bus | On | 3 · 2 · 2 · 0 · 0 · 2 · 2 | 350/350 | 5547 | 0 | 0 |
| 5 · bus | Off | 3 · 2 · 2 · 0 · 0 · 2 · 2 | 350/350 | 7876 | 0 | 0 |
| 6 · bus | On | 3 · 2 · 1 · 0 · 0 · 1 · 1 · 1 | 400/400 | 6163 | 0 | 0 |
| 6 · bus | Off | 3 · 2 · 1 · 0 · 0 · 1 · 1 · 1 | 400/400 | 8837 | 0 | 0 |
| 7 · bus | On | 3 · 3 · 2 · 0 · 0 · 2 · 2 · 2 | 400/400 | 6233 | 0 | 0 |
| 7 · bus | Off | 3 · 3 · 2 · 0 · 0 · 2 · 2 · 2 | 400/400 | 8675 | 0 | 0 |
| 8 · bus | On | 3 · 2 · 1 · 0 · 0 · 1 · 1 · 1 · 1 | 450/450 | 6524 | 0 | 0 |
| 8 · bus | Off | 3 · 2 · 1 · 0 · 0 · 1 · 1 · 1 · 1 | 450/450 | 9482 | 0 | 0 |

S2 result · All sampled stages met the checks.
