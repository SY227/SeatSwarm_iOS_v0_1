# Build 9 rendering trials

**No variant has earned release approval.** A remains installed for testing because it is the specified baseline. The same strict frame and audio rules apply to all three. The comparison uses [ebeac54](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/ebeac54e3c85dda09d19d9b7fe26ab94bf7a54b6) throughout. Subsequent work on A is recorded [separately](../index.md).

| Variant | Concert peak ms | Stress peak ms | 20 pairs | Failed invariants |
| --- | --- | --- | --- | --- |
| [A](../A-timings.md) | 11983.412 | 3183.766 | [PASS](../A-replays.md) | 160, 161, 163 |
| [B](B-timings.md) | 510.968 | 392.891 | [PASS](B-replays.md) | 160, 161, 163 |
| [C](C-timings.md) | 1215.682 | 1270.465 | [PASS](C-replays.md) | 160, 161, 163 |

Each trial uses the same stage list, clocks, audio policy, frame limits and cue limits. The evidence starts from the Build 8 source tree at `faec102`. Each patch applies to the shared Build 9 changes, including the stage preparation code. Only A is compiled in the delivered project.

| Trial | Work performed | Source preflight | Retention decision |
| --- | --- | --- | --- |
| A | Prepare textures and glyphs at entry. Keep resident references and reuse them on a same-stage reset. | PASS, 41,466,570 asset bytes | Retain provisionally. The observed hitches preclude release. |
| B | On the utility queue, decode the 16 cast images and three additional images and draw six badges. Publish a complete page on the main queue before installing the controller. Retain a snapshot on reconnection. | PASS, 41,466,570 asset bytes | Remove from the app. A cold launch must wait for the page and has no prior frame. A failing timing gate disqualifies it irrespective of the transition. |
| C | Pack the cast and both expressions, plus six status and preview badges, into a single offline texture page. Use normalized SpriteKit regions and crop the same page for UIKit. | PASS, 45,618,850 asset bytes | Remove from the app. The Linux bake added 4,152,280 bytes and a separate badge painter. The additional memory and build work did not deliver passing timing. |

The asset totals are the sum of file sizes under `app/Assets`. They exclude compression by the App Store, code and runtime memory. C retained all original source assets. Its independent decode matched the RGBA bytes in every cast slot. A software luminance check distinguished all badge states at full and half size. The timing failures alone rule out adopting the atlas. The bake check rejected a damaged page. See the preflight logs for checksums and the removal log for reversibility.

## Repeat the comparison

Use a fresh disposable checkout of the same Build 9 revision for each trial. Run `bash docs/evidence/release/swarm/prepare.sh B`, substituting A or C for the other trials. The helper applies only the selected patch and checks the asset bake and project. A has no patch. C creates a trial PNG under the existing bundled Assets folder. Discard the trial checkout after collecting its data. Never package a modified trial tree.

For each trial retain three five-minute concert profiles, three five-minute stress profiles, the 48-stop preparation audit and 20 Debug and Release replay pairs. Preserve every attempt. Use the strict validators in `ci/performance.py`, `ci/stress.py` and `tests/regressions/ClaritySpans.py`. Compare the recorded stage entry time, reset time, cue waits and peak resident bytes. Include B's deck preparation time in the cold-start comparison. Review its transition captures for pop-in and compare C's installed app size and badge captures.

Reject a trial if any INV-160 through INV-165 check fails. Missing evidence leaves the comparison open. Among qualifying trials select the smallest worst concert frame interval across the three runs. Break a tie on the lower peak resident memory. An unmeasured candidate cannot win by default.
