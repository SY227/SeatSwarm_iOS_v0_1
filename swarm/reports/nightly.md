# Bus simulation

Each configuration uses 5000 sessions of 18000 ticks (300.00 s) at 60 Hz. Every persona uses seeds 227 through 1226.

Happiness and swaps per minute are session medians. Recovery is the median wait among successes from the start or after a disruption. Timely returns count scripted disruptions resolved before the next one and within 30 s. A truncated final window with no return is excluded.

Friction combines cancellations, retargets and guard rejections per queued move. Outside drops divide by all drops. Undo divides by commits. A dash means no opportunities. Timing samples the calling thread inside the simulation step every 64 ticks, with phase set by seed. It excludes bot planning, checks and rendering.

The monitor checks structural violations, overdue requests and whether an unhappy room offers any action at the first settled tick after each disruption. It additionally searches for a score increase within three moves. If that fails, it exhausts reachable seating arrangements with the same environment and guard. A higher score found beyond three moves fails the check.

## V1-guard

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 16.00% | 0.00 s | 24.24% | 6.00 | 0.20% | 0.00% | 0.00% | 24 ticks | 0.55 / 1.43 |
| greedy | 61.83% | 0.00 s | 72.84% | 1.60 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.54 / 1.07 |
| min-swap | 92.58% | 1.57 s | 100.00% | 1.80 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.54 / 1.16 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.54 / 1.04 |
| griefer | 24.88% | 3.53 s | 44.57% | 17.80 | 80.70% | 23.05% | 41.67% | 24 ticks | 0.58 / 26.72 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 45.83 percentage points (floor 20)
- Pass · Minimum-swap timely returns 13000/13000 (floor 95%)
- Pass · Griefer happiness 24.88% versus the lower informed median of 61.83%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 26.72 µs (ceiling 1,000 µs)

554 sessions across all personas repeated a pair three times within 10 s. 1895 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V1-free

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.02 s | 0.87% | 6.00 | 0.16% | 0.00% | 0.00% | 24 ticks | 0.54 / 1.25 |
| greedy | 61.83% | 0.00 s | 73.11% | 1.60 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.54 / 1.05 |
| min-swap | 92.58% | 1.57 s | 100.00% | 1.80 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.54 / 1.06 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.54 / 1.01 |
| griefer | 0.00% | 5.95 s | 3.62% | 57.40 | 18.91% | 23.05% | 17.85% | 24 ticks | 0.57 / 32.55 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 61.83 percentage points (floor 20)
- Pass · Minimum-swap timely returns 13000/13000 (floor 95%)
- Pass · Griefer happiness 0.00% versus the lower informed median of 61.83%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 32.55 µs (ceiling 1,000 µs)

393 sessions across all personas repeated a pair three times within 10 s. 2934 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## Identical input trials

Using seed 227, each trial starts with a legal drag to one seat. A second touch arrives 1 through 22 ticks later, once at each delay on a fresh bus. Each column counts how many of the 22 attempts achieved its intended effect. These are deliberately late inputs, so the counts measure forgiveness. Human cancellation rates still require a playtest.

| Configuration | Confirm | Cancel | Retarget | Drop again on a second seat |
| --- | ---: | ---: | ---: | ---: |
| V1-guard | 12 | 15 | 12 | 15 |
| V1-free | 12 | 15 | 12 | 15 |
