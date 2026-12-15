# Bus simulation

Each configuration uses 100 sessions of 18600 ticks (310.00 s) at 60 Hz. Every persona uses seeds 227 through 246.

Happiness and swaps per minute are session medians. Recovery is the median wait among successes from the start or after a disruption. Timely returns count scripted disruptions resolved before the next one and within 30 s. A truncated final window with no return is excluded.

Friction combines cancellations, retargets and guard rejections per queued move. Outside drops divide by all drops. Undo divides by commits. A dash means no opportunities. Timing samples the calling thread inside the simulation step every 64 ticks, with phase set by seed. It excludes bot planning, checks and rendering.

The monitor checks structural violations, overdue requests and whether an unhappy room offers any action at the first settled tick after each disruption. It additionally searches for a score increase within three moves. If that fails, it exhausts reachable seating arrangements with the same environment and guard. A higher score found beyond three moves fails the check.

## V1-guard

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 19.87% | 0.00 s | 25.38% | 6.00 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 1.12 |
| greedy | 75.02% | 1.54 s | 78.46% | 1.55 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 1.08 |
| min-swap | 92.59% | 1.61 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.98 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.27 / 0.95 |
| griefer | 23.94% | 5.05 s | 44.23% | 17.71 | 81.15% | 23.03% | 40.38% | 24 ticks | 0.30 / 2.20 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 55.16 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 23.94% versus the lower informed median of 75.02%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.20 µs (ceiling 1,000 µs)

13 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V1-free

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.16 s | 1.15% | 6.00 | 0.16% | 0.00% | 0.00% | 24 ticks | 0.27 / 0.99 |
| greedy | 81.54% | 1.55 s | 79.23% | 1.55 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 1.00 |
| min-swap | 92.59% | 1.61 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.26 / 0.86 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.27 / 0.81 |
| griefer | 0.10% | 10.38 s | 4.23% | 57.68 | 19.38% | 23.03% | 16.93% | 24 ticks | 0.30 / 2.51 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 81.54 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 0.10% versus the lower informed median of 81.54%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.51 µs (ceiling 1,000 µs)

7 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V2-guard

Confirm 7, cancel 9, animation 18, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 19.96% | 0.00 s | 25.38% | 6.00 | 0.00% | 0.00% | 0.00% | 18 ticks | 0.27 / 1.00 |
| greedy | 75.28% | 1.44 s | 78.46% | 1.55 | 0.00% | 0.00% | 0.00% | 18 ticks | 0.28 / 1.28 |
| min-swap | 92.85% | 1.51 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 18 ticks | 0.27 / 0.85 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.27 / 1.02 |
| griefer | 24.31% | 4.83 s | 45.38% | 18.00 | 81.20% | 23.03% | 40.50% | 18 ticks | 0.30 / 2.24 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 55.32 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 24.31% versus the lower informed median of 75.28%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.24 µs (ceiling 1,000 µs)

12 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V2-free

Confirm 7, cancel 9, animation 18, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.06 s | 1.15% | 6.00 | 0.00% | 0.00% | 0.00% | 18 ticks | 0.28 / 0.87 |
| greedy | 81.81% | 1.45 s | 79.23% | 1.55 | 0.00% | 0.00% | 0.00% | 18 ticks | 0.27 / 0.87 |
| min-swap | 92.85% | 1.51 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 18 ticks | 0.27 / 0.76 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.27 / 0.79 |
| griefer | 0.09% | 10.18 s | 4.23% | 57.87 | 19.21% | 23.03% | 16.80% | 18 ticks | 0.29 / 2.54 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 81.81 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 0.09% versus the lower informed median of 81.81%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.54 µs (ceiling 1,000 µs)

10 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V3-guard

Confirm 18, cancel 21, animation 30, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 19.77% | 0.00 s | 25.38% | 6.00 | 0.00% | 0.00% | 0.00% | 30 ticks | 0.28 / 0.76 |
| greedy | 74.76% | 1.64 s | 78.46% | 1.55 | 0.00% | 0.00% | 0.00% | 30 ticks | 0.28 / 0.83 |
| min-swap | 92.33% | 1.71 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 30 ticks | 0.28 / 0.70 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.28 / 0.65 |
| griefer | 23.55% | 5.77 s | 41.54% | 17.71 | 81.16% | 23.04% | 40.87% | 30 ticks | 0.30 / 2.07 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 54.99 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 23.55% versus the lower informed median of 74.76%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.07 µs (ceiling 1,000 µs)

13 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V3-free

Confirm 18, cancel 21, animation 30, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.26 s | 1.15% | 6.00 | 0.32% | 0.00% | 0.00% | 30 ticks | 0.28 / 0.88 |
| greedy | 81.26% | 1.65 s | 79.23% | 1.55 | 0.00% | 0.00% | 0.00% | 30 ticks | 0.27 / 0.80 |
| min-swap | 92.33% | 1.71 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 30 ticks | 0.27 / 0.80 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.27 / 0.71 |
| griefer | 0.01% | 10.69 s | 3.85% | 57.48 | 19.43% | 23.04% | 17.05% | 30 ticks | 0.30 / 2.40 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 81.26 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 0.01% versus the lower informed median of 81.26%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.40 µs (ceiling 1,000 µs)

7 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V4-guard

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Append on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 19.87% | 0.00 s | 25.38% | 6.00 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 1.20 |
| greedy | 75.02% | 1.54 s | 78.46% | 1.55 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.72 |
| min-swap | 92.59% | 1.61 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.86 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.27 / 0.92 |
| griefer | 30.25% | 3.45 s | 49.62% | 17.42 | 79.99% | 23.03% | 41.53% | 24 ticks | 0.30 / 2.01 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 55.16 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 30.25% versus the lower informed median of 75.02%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.01 µs (ceiling 1,000 µs)

15 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V4-free

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Append on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.16 s | 1.15% | 6.00 | 0.16% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.77 |
| greedy | 81.54% | 1.55 s | 79.23% | 1.55 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.82 |
| min-swap | 92.59% | 1.61 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.73 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.27 / 0.74 |
| griefer | 0.00% | 5.56 s | 3.85% | 58.45 | 10.13% | 23.03% | 16.71% | 24 ticks | 0.30 / 2.48 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 81.54 percentage points (floor 20)
- Pass · Minimum-swap timely returns 260/260 (floor 95%)
- Pass · Griefer happiness 0.00% versus the lower informed median of 81.54%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.48 µs (ceiling 1,000 µs)

4 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## Identical input trials

Using seed 227, each trial starts with a legal drag to one seat. A second touch arrives 1 through 22 ticks later, once at each delay on a fresh bus. Each column counts how many of the 22 attempts achieved its intended effect. These are deliberately late inputs, so the counts measure forgiveness. Human cancellation rates still require a playtest.

| Configuration | Confirm | Cancel | Retarget | Drop again on a second seat |
| --- | ---: | ---: | ---: | ---: |
| V1-guard | 12 | 15 | 12 | 15 |
| V1-free | 12 | 15 | 12 | 15 |
| V2-guard | 7 | 9 | 7 | 9 |
| V2-free | 7 | 9 | 7 | 9 |
| V3-guard | 18 | 21 | 18 | 21 |
| V3-free | 18 | 21 | 18 | 21 |
| V4-guard | 12 | 15 | 12 | 0 |
| V4-free | 12 | 15 | 12 | 0 |
