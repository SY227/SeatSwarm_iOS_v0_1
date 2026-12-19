# Build 17 baseline across Builds 14–16

Of 322,235 complete intervals, 19 took more than 15 ms of main-thread CPU. Concert contributed 15 across 9 runs and Stress contributed 4 across 9 runs. 3 exceeded 33 ms. The limit for p95 is 16.7 ms. All comparisons use full precision, including frame zero.

## Shared cause and limits of attribution

The frame loop couples a continuous SpriteKit redraw to a mostly unchanged interface. In Build 16, `RideScene.redraw()` builds a new reading and calls the reading handler installed by `RideController` on each redraw. The controller checks the tool buttons and visits the note and ticket before it knows whether the visible controls need to change. The list reads UIKit scroll flags even when its final rows are the same. All 160,888 Concert intervals across these three builds contain `Rule note`, `list` and `Ticket` spans. Only 108 contain `Peek binding` and 108 contain `Peek order`, twelve per run. These counts describe calls to the paths. They do not imply that every call altered a view.

The shared, avoidable cost is entering this presentation path and preparing display state on every frame. A view change can then add binding, layout, drawing and deferred rendering to the same interval. In 8 of the 15 slow Concert intervals, CPU between callbacks exceeded the entire update. All three stalls include both phases and a rule note visit. The callback interval can include UIKit and SpriteKit work, but the clock cannot assign the whole interval to either framework or to one method.

| Build and frame | Observed work on the stalled frame |
| --- | --- |
| 14 · 11424 | Scenery changed at tick 11760. Peek order cost 6.201 ms. Ticket ink took 13.869 ms within the 18.46 ms between callbacks. |
| 15 · 14193 | At tick 14400 the rule note took 17.442 ms, including only 0.049 ms in the list. Button visibility changed at the end of the ride. Another 12.037 ms fell between callbacks. |
| 16 · 17266 | Idle after restart. The note took 2.016 ms and the ticket 0.007 ms. No list binding, note layout, footer change or ticket ink was recorded. The gap from hint end to sign start was 6.845 ms during the update, and 24.430 ms fell between callbacks. |

Move the comparison ahead of UIKit, with explicit invalidation for changes to input state, stage, accessibility and layout. Prepare the controls and reusable artwork at entry and avoid rewriting static scene state during animation. Stress also recorded detail binding with more than 8 ms in note layout twice. The original clocks and the three-run maximum remain necessary to test these changes.

## Native run inventory

| Build | Profile | Run | Intervals | p95 ms | Peak ms | Over 15 ms | Over 33 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 14 | Concert | 1 | 17,950 | 2.316459 | 16.784125 | 1 | 0 |
| 14 | Concert | 2 | 17,887 | 1.828708 | 11.424875 | 0 | 0 |
| 14 | Concert | 3 | 17,612 | 2.337041 | 34.789167 | 3 | 1 |
| 14 | Stress | 1 | 18,001 | 1.597000 | 10.519541 | 0 | 0 |
| 14 | Stress | 2 | 17,853 | 2.096083 | 16.882666 | 1 | 0 |
| 14 | Stress | 3 | 18,232 | 0.769917 | 6.918834 | 0 | 0 |
| 15 | Concert | 1 | 17,671 | 2.190208 | 38.662917 | 3 | 1 |
| 15 | Concert | 2 | 17,816 | 2.166250 | 14.697666 | 0 | 0 |
| 15 | Concert | 3 | 18,030 | 1.331875 | 16.397416 | 1 | 0 |
| 15 | Stress | 1 | 18,094 | 1.873334 | 15.599708 | 1 | 0 |
| 15 | Stress | 2 | 17,600 | 2.025834 | 24.671167 | 1 | 0 |
| 15 | Stress | 3 | 17,948 | 1.730375 | 20.180834 | 1 | 0 |
| 16 | Concert | 1 | 18,001 | 2.048458 | 15.991125 | 2 | 0 |
| 16 | Concert | 2 | 17,963 | 2.007375 | 22.083459 | 1 | 0 |
| 16 | Concert | 3 | 17,958 | 2.340166 | 36.438542 | 4 | 1 |
| 16 | Stress | 1 | 18,016 | 1.587416 | 9.316334 | 0 | 0 |
| 16 | Stress | 2 | 17,782 | 2.536084 | 13.066458 | 0 | 0 |
| 16 | Stress | 3 | 17,821 | 1.722459 | 11.608542 | 0 | 0 |

## Every interval above 15 ms of app CPU

Each row uses the original zero-based frame index and the two simulation stamps bounding it. The six largest named spans use the maximum per name and are rounded to three decimals. Their durations can overlap. For example, the list is inside the rule note. Do not add them. The wall column uses the spacing between SpriteKit timestamps. It can differ in either direction from CPU time measured between actual callbacks. Thresholds apply to thread CPU.

Activity labels follow the Concert timeline, reset boundaries and recorded binding, landing or ring events. Idle describes an interval without an identified transition. Animation can continue. Stress changes its selected reading at half-second boundaries.

### Entry (1)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 15 | Stress 3 | 0 | 0 → 2 | 20.180834 | 38.659708 | Main between callbacks 18.786, Frame update 1.367, Rule note 0.868, Detail binding 0.413, Note layout 0.266, Stress layout 0.113 |

### Entry after reset (1)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 15 | Concert 3 | 14354 | 0 → 0 | 16.397416 | 36.658958 | Main between callbacks 11.327, Frame update 4.887, Ticket 2.267, Ticket ink 1.340, sign 1.331, Rule note 0.653 |

### Idle (2)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 14 | Concert 1 | 2297 | 2337 → 2338 | 16.784125 | 16.666667 | Main between callbacks 16.534, Frame update 0.237, Rule note 0.029, list 0.020, sign 0.015, SKView render preparation 0.013 |
| 16 | Concert 1 | 10953 | 11077 → 11078 | 15.991125 | 16.666667 | Frame update 15.034, Main between callbacks 0.942, Rule note 0.058, list 0.033, sign 0.031, SKView render preparation 0.015 |

### Idle after reset (3)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 14 | Concert 3 | 15462 | 1447 → 1448 | 19.870417 | 44.037458 | Main between callbacks 19.332, Frame update 0.528, Rule note 0.253, list 0.117, sign 0.016, hint 0.013 |
| 16 | Concert 3 | 17266 | 3012 → 3013 | 36.438542 | 39.637917 | Main between callbacks 24.430, Frame update 11.816, Rule note 2.016, list 1.781, sign 1.256, Session dispatch 0.499 |
| 16 | Concert 3 | 17267 | 3013 → 3015 | 17.449583 | 27.028750 | Frame update 9.290, Main between callbacks 7.555, Rule note 3.523, list 2.119, SKView render preparation 0.604, Evaluate actions 0.579 |

### Idle before end (2)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 15 | Concert 1 | 14189 | 14395 → 14396 | 16.234750 | 16.666667 | Main between callbacks 8.132, Frame update 8.082, Rule note 0.369, list 0.032, Session dispatch 0.025, sign 0.024 |
| 15 | Concert 1 | 14190 | 14396 → 14397 | 15.404750 | 16.666667 | Frame update 11.848, Rule note 5.486, list 4.986, Main between callbacks 3.243, Session dispatch 0.658, SKView render preparation 0.315 |

### Neighbour ring (2)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 16 | Concert 2 | 406 | 430 → 431 | 22.083459 | 34.869042 | Main between callbacks 21.133, Frame update 0.840, SKView render preparation 0.111, Evaluate actions 0.094, Rule note 0.090, list 0.060 |
| 16 | Concert 3 | 424 | 432 → 433 | 15.694667 | 16.666667 | Main between callbacks 13.865, Frame update 1.782, ring 0.138, SKView render preparation 0.048, Rule note 0.044, Evaluate actions 0.042 |

### Reading update (2)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 14 | Stress 2 | 16204 | 16470 → 16470 | 16.882666 | 2.612083 | Frame update 11.212, Rule note 9.926, Detail binding 9.903, Note layout 8.013, Main between callbacks 5.380, Stress layout 0.493 |
| 15 | Stress 1 | 5157 | 5160 → 5163 | 15.599708 | 51.404792 | Frame update 9.837, Rule note 9.376, Detail binding 9.336, Note layout 8.204, Main between callbacks 5.752, audio 0.222 |

### Ride end (2)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 14 | Concert 3 | 13998 | 14399 → 14400 | 22.700042 | 33.354208 | Frame update 21.205, Rule note 8.656, Main between callbacks 1.457, audio 0.060, Snapshot handoff 0.054, SKView render preparation 0.038 |
| 15 | Concert 1 | 14193 | 14399 → 14400 | 38.662917 | 50.941583 | Frame update 26.389, Rule note 17.442, Main between callbacks 12.037, audio 0.870, Snapshot handoff 0.852, Session dispatch 0.318 |

### Scenery switch (3)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 14 | Concert 3 | 11424 | 11759 → 11760 | 34.789167 | 47.824000 | Main between callbacks 18.461, Frame update 16.297, Ticket ink 13.869, Ticket 8.261, Rule note 7.051, list 7.035 |
| 16 | Concert 1 | 13315 | 13439 → 13440 | 15.599875 | 33.333333 | Frame update 12.161, Rule note 7.503, list 7.480, Peek order 6.957, Main between callbacks 3.393, Ticket 2.893 |
| 16 | Concert 3 | 6638 | 6719 → 6720 | 15.007333 | 16.666667 | Frame update 12.135, Ticket 8.464, Main between callbacks 2.829, Rule note 2.619, list 2.594, Peek order 2.068 |

### Stress animation (1)

| Build | Profile | Frame | Ticks | App ms | Wall ms | Largest spans in ms |
| --- | --- | ---: | --- | ---: | ---: | --- |
| 15 | Stress 2 | 9164 | 9400 → 9402 | 24.671167 | 40.856167 | Main between callbacks 24.567, Frame update 0.092, SKView render preparation 0.012, Evaluate actions 0.007, Physics and constraints 0.004, Stress layout 0.004 |

## Provenance

Each run uses the long profile at the root of its matching `release-profile-performance-N` or `release-profile-stress-N` artifact. The validator joins every SpriteKit interval in `Performance.json` or `StressProfile.json` to its matching `FrameWork.json` record. The audit verifies the commit, input fingerprint, complete phase coverage and distinct traces. It excludes the separate short soundtrack trials.

- Build 14 · [c54d384](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/c54d38460a666d38d38af1ba11f25300602916e8) · [run 50422652019](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50422652019) · inputs `5fbfaf45dd1eddcd49895fe13e2fabc20f0793f416e155f660f1f8f5f3612254`
- Build 15 · [a375aff](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/a375affa67b183bd1cfe6a3f6f8cc7bdf6dfd933) · [run 50434411200](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50434411200) · inputs `2ea9fe7bb6fddfcdfbc0ba22d11b6b501c4ff59d14e8b65a517b31a4b1a2d6ad`
- Build 16 · [543fb87](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/543fb87b7264f5a3423b478f6f23f0a023a96908) · [run 50444866999](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50444866999) · inputs `b87c115d7e4b3fe8456a02e76f876d41e9f60fe9658ab29c619a720bb029c491`
