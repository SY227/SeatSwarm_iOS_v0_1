# Bus simulation

Each configuration uses 100 sessions of 7200 ticks (120.00 s) at 60 Hz. Every persona uses seeds 227 through 246.

Happiness and swaps per minute are session medians. Recovery is the median wait among successes from the start or after a disruption. Timely returns count scripted disruptions resolved before the next one and within 30 s. A truncated final window with no return is excluded.

Friction combines cancellations, retargets and guard rejections per queued move. Outside drops divide by all drops. Undo divides by commits. A dash means no opportunities. Timing samples the calling thread inside the simulation step every 64 ticks, with phase set by seed. It excludes bot planning, checks and rendering.

The monitor checks structural violations, overdue requests and whether an unhappy room offers any action at the first settled tick after each disruption. Run with `--probe` to search each of those positions for an improvement within three moves.

## V1-guard

Confirm 12, cancel 15, animation 24, buffer 9 ticks. Replace on retouch.

| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| random | 0.00% | 3.10 s | 2.50% | 6.00 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.66 / 2.53 |
| greedy | 82.51% | 2.03 s | 79.38% | 2.00 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.65 / 1.30 |
| min-swap | 90.44% | 1.90 s | 100.00% | 2.00 | 0.00% | 0.00% | 0.00% | 24 ticks | 0.66 / 2.58 |
| idle | 0.00% | — | 0.00% | 0.00 | — | — | — | — | 0.66 / 2.56 |
| griefer | 0.00% | 10.70 s | 6.25% | 57.75 | 19.44% | 23.04% | 16.81% | 24 ticks | 0.69 / 16.50 |

### S2 observations

- Pass · 0 sessions with invariant or latency failures, 0 stall or no-move findings, unmeasured unresolved searches
- Pass · Idle happiness 0.00% (ceiling 30%)
- Pass · Greedy advantage over random 82.51 percentage points (floor 20)
- Pass · Minimum-swap timely returns 100/100 (floor 95%)
- Pass · Griefer happiness 0.00% versus the lower informed median of 82.51%
- Pass · Greedy sessions with a repeated pair 0.00% (ceiling 1%)
- Pass · Worst persona p99 16.50 µs (ceiling 1,000 µs)

5 sessions across all personas repeated a pair three times within 10 s. 63 shortened windows were excluded.

Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.

