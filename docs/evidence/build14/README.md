# Seat Swarm 0.9.0 (14)

The [Build 12 inventory](build12.sha256) pins [bc90cbd](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/bc90cbd957856fb63dea7fe09cd7dce2bdd8524c). The 162 audio files, v1 rollback bank, v2 tracks and both manifests remain byte-identical. A is the shipping player. The store still offers Full Journey at US $5.99 with Family Sharing off.

## Rush selection

[Performance 1](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50405925492/job/155519995387) recorded one CPU stall in 488 intervals. The last simulation stamp before the selection was tick 351. The move ran at tick 363. The winning cue burst at tick 387 took 17.903 ms of frame CPU and its longest cue wait was 4.887 ms.

| Build 12 Rush | Frame | Tick | Wall ms | App CPU ms | Rule note ms | Detail binding ms | Layout ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A selection | 334 | 351 | 57.289 | 40.442 | 29.470 | 12.539 | 10.183 |
| C selection | 353 | 359 | 16.667 | 1.978 | 0.881 | 0.307 | 0.233 |

The A frame spent 40.159 ms between SpriteKit callbacks. The last three columns are nested spans. Selection opened a rider sheet which the destination cleared in the same turn. C peaked on a different frame, 370 at tick 385, at 10.005 ms. This comparison localizes the avoidable work without assuming that the mix caused it.

The game commits the selection immediately and draws the latest state in its existing update. A selection that persists still appears on the next frame. VoiceOver, paused views and the inventory walk keep immediate display. N4 replays all original frame totals and the complete peak timeline through the live grader. It must reject p95 2.961375 ms and peak 40.442083 ms because the peak exceeds 33 ms. The original clock, entry and frame zero remain intact.

## Concert and live profiles

[Performance 2](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50405925492/job/155519995169) exceeded 510 seconds on a second cold compile after Concert. A and C spent about 383 and 306 seconds on those disposable builds. The 510-second deadline is unchanged. Concert and the control builds use incremental Swift compilation at Release optimization on the simulator. The device project retains whole-module optimization.

A recorded receipt binds the successful Concert build to the source, simulator and executable. A installs that product directly. B and C apply their respective player patch in the same checkout and reuse DerivedData. The runner restores the original source before grading and verifies each player hash. N5 uses a simulated Mac command boundary to exercise real scripts. Only the live RG-4 artifacts can establish 21 distinct passing traces, seven per preset, plus the six long runs.

## Release gallery and StoreKit

The [gallery](../../Captures/README.md) adds a solver-verified Bus Rush wave, Wedding Remix with preview stamps and a café postcard with three keepsakes. The last two use in-memory progress. N6 rejects each missing or duplicated addition. The gallery manifest binds all 16 images to one source.

The [iOS 26.5 sentinel](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50405925492/job/155519995181) selected Xcode 26.6. The cold probe and all nine observations reproduced FB22237318. Each full suite verified 13/13 writable catalogs, passed 4/17 cases and settled 0/13 purchases. StoreKit Test could not read back the enabled disableDialogs setting before any purchase. The job showed no boot timeout or test retry. This is consistent with the Apple simulator storefront limitation. It earns no blocking credit. Keep the 9/9 requirements on 26.2 and the newest runtime, including the original approval assertions.

## Release decision

Run `make upgrade-check` for the portable checks, including `make ost-install-check` and `make release-check`. N1–N3 retain the Rush wait, approval finish and Wedding stall controls. Verify the three GitHub workflows together on the gallery commit. Simon’s D36 iPhone play, sandbox purchase, five-minute Instruments trace with hitch ratio and LT-7 through LT-11 listening checks remain open.
