# Invariant register

The links open the corresponding Swift tests. The application also checks its live scene for labels under the QA launch flag. The solver and swarm exercise reachable samples. Only tested positions carry a result.

| ID | Contract | Test |
| --- | --- | --- |
| INV-01 | One occupant per cushion | [INV-01.swift](../tests/properties/INV-01.swift) |
| INV-02 | Occupant and location agree | [INV-02.swift](../tests/properties/INV-02.swift) |
| INV-03 | Every passenger accounted for | [INV-03.swift](../tests/properties/INV-03.swift) |
| INV-04 | Reserved cushions stay empty | [INV-04.swift](../tests/properties/INV-04.swift) |
| INV-05 | No pending overlap | [INV-05.swift](../tests/properties/INV-05.swift) |
| INV-06 | Exchange changes only its two seats | [INV-06.swift](../tests/properties/INV-06.swift) |
| INV-07 | Cancellation keeps the original seating | [INV-07.swift](../tests/properties/INV-07.swift) |
| INV-08 | Invalid requests cannot enter the queue | [INV-08.swift](../tests/properties/INV-08.swift) |
| INV-09 | Grace boundaries and maximum latency | [INV-09.swift](../tests/properties/INV-09.swift) |
| INV-10 | Busy input expiration and seat grace | [INV-10.swift](../tests/properties/INV-10.swift) |
| INV-11 | Only the system interrupts a commit | [INV-11.swift](../tests/properties/INV-11.swift) |
| INV-12 | Replay hash equality | [INV-12.swift](../tests/properties/INV-12.swift) |
| INV-13 | Total bounded preference scores | [INV-13.swift](../tests/properties/INV-13.swift) |
| INV-14 | Spatial locality | [INV-14.swift](../tests/properties/INV-14.swift) |
| INV-15 | Advance warning and update rate limits | [INV-15.swift](../tests/properties/INV-15.swift) |
| INV-16 | Undo restores seating and recomputes mood | [INV-16.swift](../tests/properties/INV-16.swift) |
| INV-17 | Bounded recovery on the scripted route | [INV-17.swift](../tests/properties/INV-17.swift) |
| INV-18 | Guard protects moved riders and sum | [INV-18.swift](../tests/properties/INV-18.swift) |
| INV-19 | No labels or meters in play | [INV-19.swift](../tests/properties/INV-19.swift) |
| INV-20 | Graph capacity, topology and side tags match the seating | [INV-20.swift](../tests/properties/INV-20.swift) |
| INV-21 | Scenery timeline and hash are deterministic | [INV-21.swift](../tests/properties/INV-21.swift) |
| INV-22 | Systemic view follows visibility or ignores it with the flag off | [INV-22.swift](../tests/properties/INV-22.swift) |
| INV-23 | Malformed stage data produces typed failures | [INV-23.swift](../tests/properties/INV-23.swift) |
| INV-24 | Both guards have timed solutions at every scripted interval | [INV-24.swift](../tests/properties/INV-24.swift) |
| INV-25 | Reachable unhappy samples have bounded improvements | [INV-25.swift](../tests/properties/INV-25.swift) |
| INV-26 | Ordered unlocks and monotone completed prefix | [INV-26.swift](../tests/properties/INV-26.swift) |
| INV-27 | Legal flow edges, all screens reachable and equivalent skips | [INV-27.swift](../tests/properties/INV-27.swift) |
| INV-28 | Save round trips and safe rejection of corrupt or future files | [INV-28.swift](../tests/properties/INV-28.swift) |
| INV-29 | Legacy campaign ending based on weighted happy ticks | [INV-29.swift](../tests/properties/INV-29.swift) |
| INV-30 | No text or meters during play across all venues | [INV-30.swift](../tests/properties/INV-30.swift) |
| INV-31 | The original bus traces preserve every v1 hash | [INV-31.swift](../tests/properties/INV-31.swift) |
| INV-32 | VIEW changes give at least 144 ticks of warning | [INV-32.swift](../tests/properties/INV-32.swift) |
| INV-33 | Stage signatures remain distinct when seats are relabeled | [Regression](../tests/regressions/StageUniquenessTests.swift) |
| INV-34 | A reachable pause ticket at least 44 points square in playable scenes | [Simulator tour](../app/Debug/Tour.swift) |
| INV-35 | Completed stage replays return to the map with best lanterns intact | [Journey](../tests/regressions/DioramaJourneyTests.swift) |
| INV-36 | One invalid file leaves the other 47 stages playable | [Isolation](../tests/regressions/StageIsolationTests.swift) |
| INV-37 | Changing the camera does not change the simulation hash | [Live camera checks](../app/Debug/Tour.swift) |
| INV-38 | Cues resolve to art and audio | [Curve and binding checks](../tools/check_curve.py) |
| INV-39 | Settling requires the last wave and continuous comfort, with a hard cap | [Room rules](../tests/regressions/RideRulesTests.swift) |
| INV-40 | Calls obey room and rider cooldowns | [Call tests](../tools/audio/CallTests.swift) |
| INV-41 | Access to later stages is independent of saved progress | [Progress tests](../tests/regressions/PassProgressTests.swift) |
| INV-42 | Resumed and uninterrupted rides converge on the same hash | [Snapshot tests](../tests/regressions/RideSnapshotTests.swift) |
| INV-43 | Hints leave the simulation and scoring untouched | [Room rules](../tests/regressions/RideRulesTests.swift) |
