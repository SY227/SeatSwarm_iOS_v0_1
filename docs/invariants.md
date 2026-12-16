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
| INV-19 | No labels or meters inside the SpriteKit play area | [INV-19.swift](../tests/properties/INV-19.swift) |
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
| INV-30 | Keep text and meters outside the padded room in every venue | [INV-30.swift](../tests/properties/INV-30.swift) |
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
| INV-44 | Must badges follow core satisfaction and pending motion | [Truth samples](../tests/properties/INV-44.swift) |
| INV-45 | Every preference has a pictogram and spoken phrase | [Coverage](../tests/properties/INV-44.swift) |
| INV-46 | SE sign bounds, sizes and face clearance | [9,600 seatings](../tests/properties/INV-46.swift) |
| INV-47 | The readout, visibility and camera leave the replay untouched | [Visibility](../tests/properties/INV-44.swift) and [tour](../app/Debug/Tour.swift) |
| INV-48 | Hover statuses match a commit with no intervening event | [Forecast](../tests/properties/INV-44.swift) |
| INV-49 | The graph follows the floor plan, walls, windows and focus | [Derivation](../tests/properties/FloorPlanTests.swift) |
| INV-50 | Paths stay open and projected hit areas remain reachable | [Paths](../tests/properties/FloorPlanTests.swift) and [target sizes](../tests/regressions/ProjectionFixture.swift) |
| INV-51 | Background saturation and edge density stay below the room thresholds | [Raster comparison](../ci/calm.py) and [negative controls](../tests/regressions/test_calm.py) |
| INV-52 | At least 44 rooms meet the pace goal. Integer par ratio and step checks apply to timed rooms after the single-swap tutorial | [Curve](../tools/check_curve.py) |
| INV-53 | The persistent note lists ordered wishes or Today | [Readout](../tests/properties/INV-44.swift) and [selection](../tests/regressions/LiveReadoutTests.swift) |
| INV-54 | The ticket and pips count riders meeting every required wish | [Pips](../tests/properties/INV-44.swift) |
| INV-55 | Grayscale badges differ by shape and luminance | [Simulator audit](../app/Debug/Tour.swift) |
| INV-56 | No SpriteKit numerals. Only the completion ticket has a numeric live readout | [Boundary lint](../lint/check.py) and [hierarchy](../app/Debug/Tour.swift) |
| INV-57 | Interactive controls keep an eight-point gap from the clipped room | [Measured frames](../ci/frames.py) |
| INV-58 | A legal preview predicts the next happy count in the absence of disruption | [Hover checks](../tests/properties/INV-44.swift) |
| INV-59 | Entry releases input after the banner disappears. Modals pause the simulation | [Frame audit](../app/Debug/FrameAudit.swift) and [input guards](../tests/regressions/LiveReadoutTests.swift) |
