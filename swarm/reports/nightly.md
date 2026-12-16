# Bus simulation

Each configuration uses 5000 sessions of 18000 ticks (300.00 s) at 60 Hz. Every persona uses seeds 227 through 1226.

Happiness and swaps per minute are session medians. Recovery is the median wait among successes from the start or after a disruption. Timely returns count scripted disruptions resolved before the next one and within 30 s. A truncated final window with no return is excluded.

Friction combines cancellations, retargets and guard rejections per queued move. Outside drops divide by all drops. Undo divides by commits. A dash means no opportunities. Timing samples the calling thread inside the simulation step every 64 ticks, with phase set by seed. It excludes bot planning, checks and rendering.

The monitor checks structural violations, overdue requests and whether an unhappy room offers any action at the first settled tick after each disruption. It additionally searches for a score increase within three moves. If that fails, it exhausts reachable seating arrangements with the same environment and guard. A higher score found beyond three moves fails the check.

## V1-guard

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.07 s | 0.81% | 6.00 | 0.11% | 0.00% | 0.00% | 24 ticks | 1.22 / 3.99 |
| greedy | 71.89% | 1.70 s | 76.19% | 1.80 | 0.00% | 0.00% | 0.00% | 24 ticks | 1.22 / 3.94 |
| min-swap | 91.47% | 1.93 s | 100.00% | 2.00 | 0.00% | 0.00% | 0.00% | 24 ticks | 1.22 / 3.96 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 1.22 / 3.91 |
| griefer | 0.00% | 6.54 s | 3.69% | 58.00 | 19.12% | 23.05% | 17.65% | 24 ticks | 1.29 / 21.68 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 71.89 percentage points (floor 20)
- Pass · Minimum-swap timely returns 13000/13000 (floor 95%)
- Pass · Griefer happiness 0.00% versus the lower informed median of 71.89%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 21.68 µs (ceiling 1,000 µs)

384 sessions across all personas repeated a pair three times within 10 s. 2931 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## V1-free

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.07 s | 0.81% | 6.00 | 0.11% | 0.00% | 0.00% | 24 ticks | 1.23 / 4.00 |
| greedy | 71.89% | 1.70 s | 76.19% | 1.80 | 0.00% | 0.00% | 0.00% | 24 ticks | 1.22 / 3.94 |
| min-swap | 91.47% | 1.93 s | 100.00% | 2.00 | 0.00% | 0.00% | 0.00% | 24 ticks | 1.22 / 3.96 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 1.22 / 3.93 |
| griefer | 0.00% | 6.54 s | 3.69% | 58.00 | 19.12% | 23.05% | 17.65% | 24 ticks | 1.29 / 21.83 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, 0 unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 71.89 percentage points (floor 20)
- Pass · Minimum-swap timely returns 13000/13000 (floor 95%)
- Pass · Griefer happiness 0.00% versus the lower informed median of 71.89%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 21.83 µs (ceiling 1,000 µs)

384 sessions across all personas repeated a pair three times within 10 s. 2931 shortened windows were excluded.

The solver found 0 unhappy positions where legal moves could never improve the score before the next environment change.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

## Identical input trials

Using seed 227, each trial starts with a legal drag to one seat. A second touch arrives 1 through 22 ticks later, once at each delay on a fresh bus. Each column counts how many of the 22 attempts achieved its intended effect. These are deliberately late inputs, so the counts measure forgiveness. Human cancellation rates still require a playtest.

| Configuration | Confirm | Cancel | Retarget | Drop again on a second seat |
| --- | ---: | ---: | ---: | ---: |
| V1-guard | 12 | 15 | 12 | 15 |
| V1-free | 12 | 15 | 12 | 15 |
