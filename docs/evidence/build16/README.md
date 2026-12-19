# Seat Swarm 0.9.0 (16)

The [Build 15 inventory](build15.sha256) identifies [a375aff](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/a375affa67b183bd1cfe6a3f6f8cc7bdf6dfd933). Only the rider note, celebration rendering and four version settings change in the app. The StoreKit implementation, 162 audio files, music manifests, 48 stages and simulation remain pinned.

## Last Concert frame

[Build 15 performance 1](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50434411200/job/155615428692) recorded 17,671 intervals. App p95 was 2.190208 ms. [Frame 14193](../../../tests/regressions/ConcertFooter.json) crossed ticks 14399 to 14400. It consumed 38.662917 ms of main-thread CPU over 50.941583 ms elapsed. The same transition used 2.363041 and 2.320000 ms on the other runners.

The note took 17.442083 ms, including 0.048583 ms for the list. The ticket took 0.155334 ms. There was no ticket drawing, list reorder, note layout or scene reset span in this interval. About 17.220 ms fell before the list, where Undo disappears and Hint becomes the only control. The trace cannot distinguish individual UIKit calls in that section. An additional 12.0365 ms fell between callbacks. The measurements are nested and cannot be added together.

## Changes and checks

Prepare the full-width Hint at the final list position. Preserve the existing scroll position and accessibility order, and avoid a redundant visibility change when switching buttons. Separate visibility and speech timings help identify remaining UIKit work. Prebuild the movement, scale and fade actions for each celebration particle. Keep all previous durations, directions, colors, counts and positions.

The [footer probe](../../../tests/regressions/ConcertFooter.py) rejects the old frame with the original 33 ms limit. It exercises the live setter with test controls. The [particle probe](../../../tests/regressions/ConcertBurst.py) checks action reuse. These checks cannot establish native performance.

## Release conditions

Require all three GitHub workflows on the gallery commit, including six long profiles and 21 distinct soundtrack traces. CPU p95 must stay at or below 16.7 ms with no frame above 33 ms. Preserve every entry frame and cue. Each mandatory StoreKit runtime must pass 9/9. The iOS 26.5 storefront diagnostic earns no blocking credit.

The [gallery](../../Captures/README.md) carries the simulator source fingerprint. Simon retains the separate D36 iPhone play, sandbox purchase, five-minute Instruments recording with hitch ratio and LT-7 through LT-11 listening checks.
