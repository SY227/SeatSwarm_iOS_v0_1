# Bus simulation

Each configuration uses 10000 sessions of 18600 ticks (310.00 s) at 60 Hz. Every persona uses seeds 227 through 2226.

Happiness and swaps per minute are session medians. Recovery is the median wait among successes from the start or after a disruption. Timely returns count scripted disruptions resolved before the next one and within 30 s. A truncated final window with no return is excluded.

Friction combines cancellations, retargets and guard rejections per queued move. Outside drops divide by all drops. Undo divides by commits. A dash means no opportunities. Timing samples the calling thread inside the simulation step every 64 ticks, with phase set by seed. It excludes bot planning, checks and rendering.

The monitor checks structural violations, overdue requests and whether an unhappy room offers any action at the first settled tick after each disruption. It additionally searches for a score increase within three moves. If that fails, it exhausts reachable seating arrangements with the same environment and guard. A higher score found beyond three moves fails the check.

## V1-guard

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 17.77% | 0.50 s | 24.25% | 6.00 | 0.35% | 0.00% | 0.00% | 24 ticks | 0.29 / 0.84 |
| greedy | 63.00% | 0.00 s | 72.57% | 1.55 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.76 |
| min-swap | 92.83% | 1.57 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.75 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.28 / 0.70 |
| griefer | 26.33% | 4.00 s | 44.49% | 17.61 | 81.03% | 23.05% | 42.17% | 24 ticks | 0.31 / 2.07 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 45.23 percentage points (floor 20)
- Pass · Minimum-swap timely returns 26000/26000 (floor 95%)
- Pass · Griefer happiness 26.33% versus the lower informed median of 63.00%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.07 µs (ceiling 1,000 µs)

1133 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V1-free

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 2.92 s | 0.72% | 6.00 | 0.33% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.88 |
| greedy | 63.00% | 0.00 s | 72.82% | 1.55 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.84 |
| min-swap | 92.83% | 1.57 s | 100.00% | 1.74 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.28 / 0.83 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.28 / 0.75 |
| griefer | 0.01% | 7.42 s | 3.70% | 57.29 | 19.02% | 23.05% | 17.87% | 24 ticks | 0.30 / 2.42 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 63.00 percentage points (floor 20)
- Pass · Minimum-swap timely returns 26000/26000 (floor 95%)
- Pass · Griefer happiness 0.01% versus the lower informed median of 63.00%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 2.42 µs (ceiling 1,000 µs)

770 sessions across all personas repeated a pair three times within 10 s. 0 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## Identical input trials

Using seed 227, each trial starts with a legal drag to one seat. A second touch arrives 1 through 22 ticks later, once at each delay on a fresh bus. Each column counts how many of the 22 attempts achieved its intended effect. These are deliberately late inputs, so the counts measure forgiveness. Human cancellation rates still require a playtest.

| Configuration | Confirm | Cancel | Retarget | Drop again on a second seat |
| --- | ---: | ---: | ---: | ---: |
| V1-guard | 12 | 15 | 12 | 15 |
| V1-free | 12 | 15 | 12 | 15 |
