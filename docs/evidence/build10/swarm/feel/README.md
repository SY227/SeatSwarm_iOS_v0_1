# Swarm 3 · motion and touch

The comparison uses one copy of the production simulation and a separate build of each motion policy. Only A is installed. The [cartoon control](B.patch) and [linear control](C.patch) apply in temporary directories. Each patch must reverse to the original motion and haptic source bytes. [Portable check](controls.log) · [Swift observations](study.log)

| Candidate | Lift and exchange | Landing and haptics |
| --- | --- | --- |
| A | Three distinct anticipation poses. A weighted transfer separates the rising rider from the yielding one. | Contact, rebound and a short reaction for each cast member. Six typed feedback events. |
| B | Same lift and swap as A. | Three squash-and-spring cycles, beginning with 30% compression and a 100-unit rebound. Same six events. |
| C | Fixed lift pose and direct linear interpolation. | Snap to rest and retain a single land pulse. |

## Reproduce

Run `python3 -B ci/feel.py` at the project root with Swift 6.0.3. The [probe](../../../../../ci/FeelStudy.swift) uses the real `RiderMotion` functions, dispatches each `HapticEvent` to a recording sink and enumerates the valid opening drops at stops 1, 9, 25 and 41. That is 336 releases per candidate. Every trace must queue on its first tick, advance on its first travel frame and commit exactly 24 ticks after release. The digest folds every state from release to commit. A deliberate one-frame hold must fail the continuity check. `make upgrade-check` also compares every `FEEL` line with the archived sample.

The timing comparison establishes simulation equivalence at 60 Hz. Native Debug and Release replays separately measure A’s dispatch timing. Only A runs in the six frame and art profiles. The simulation cannot resolve a sub-millisecond touch difference or rate how a pulse feels in someone's hand.

## Reading the measurements

The [geometry check](../../../../../ci/feel.py) samples both deployed cutouts of each rider. It takes the first and last alpha-covered pixel of each occupied scan line, transforms them with the upright or crouching posture, and applies each candidate’s 12 landing frames plus the settled pose. It includes the two breathing extrema, directional facing, foot anchor and vertical clamp. The same four safe rectangles used by the UIKit gallery give 16 room and viewport combinations.

- **minHeightPt** is the smallest projected silhouette height. The SE and full-width cases retain the existing 44 pt readability bound. Narrow Split View compares against the static control because its 303 pt play window scales down every character. A must retain at least 99% of C’s minimum in every view. The padded tap targets remain at least 56 pt.
- **ringGapPt** measures the closest signed separation from another seat’s ring envelope within the room. A negative value identifies a possible intersection of the two bounding boxes. **atRiskPoses** counts once per artwork and frame if any placement could cross a ring. This tests all other seats, including positions where no ring is active. It cannot establish actual pixel overlap.
- **uiGapPt** is the separate INV-57 gap between the masked play area and the paper or control bands. The probe verifies every padded target and ring fits inside the mask at overview, and requires an eight-point gutter. The native UIKit checks independently measure actual margins and hit routing.
- **arcSplitPt** is the difference in the two riders’ mid-transfer vertical offsets. The transfer may intentionally cross another rider during travel. The clearance model evaluates landings, excluding simultaneous celebration effects, idle distractions, finger momentum and the moving camera.

A keeps the extra motion only if its trace matches C and its landing envelopes stay clear. B is a negative control for lost height and ring clearance. The final assessment of tactile clarity and listening belongs on the [device sheet](../../device-pass.csv).
