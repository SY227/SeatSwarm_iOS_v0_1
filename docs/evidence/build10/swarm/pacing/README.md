# Rush Commuter pacing

**Keep A.** In the [Swift run](curves.log), all 192 bots cleared wave 8. By wave 12, 114 remained with Calming Ripple and 98 with the points rule. The fixed interval let all 192 reach wave 16. Ripple offered 169 distinct alternatives across 384 boards, or 0.440 per wave. The fixed pace offered 66, or 0.172 per wave.

Move order mattered. Of the 127 timed trials that Ripple saved, 120 also had a two-move solution that would have missed the deadline. In those trials, choosing the sweep first kept the wave alive. All 680 replay comparisons matched at every tick.

| Bots surviving | Wave 8 | Wave 12 | Wave 16 |
| --- | ---: | ---: | ---: |
| A · Calming Ripple | 192 | 114 | 76 |
| B · Numeric combo | 192 | 98 | 72 |
| C · Fixed pace | 192 | 192 | 192 |

## Method

The comparison uses the same 384 verified boards for all three variants. Each of the six venues has four seeds, 227 through 230, and 16 waves per seed. Eight bots per venue and seed take 90 through 300 ticks in steps of 30 to choose and release each move. That represents 1.5 to 5 seconds at 60 Hz, plus the actual swap latency. These are deliberate speed profiles for skilled players with perfect planning. They do not estimate human completion rates.

| Variant | Rule | Deciding test |
| --- | --- | --- |
| A · Calming Ripple | Begin at 18 seconds, subtract one second each wave to a six-second floor. A sweep grants 120 ticks once per wave. | All 192 bots must clear wave 7. Some must drop out by wave 12. The fastest bot must reach wave 16 on every route. |
| [B · Numeric combo](B.patch) | Use the same declining interval. Replace time credit with a point multiplier displayed over play. | The actual INV-56 check rejects the SpriteKit label. The [portable run](portable.log) records that exact failure. No device feel verdict is inferred. |
| [C · Fixed pace](C.patch) | Keep the first wave's interval. Chains give no time credit. | A must offer more distinct choices than C and must show a same-length decision that changes a timeout into a win. |

## Reading the evidence

The [curve](curves.log) reports cumulative survivors. A bot that misses a deadline stays out of the survival count. The comparison still examines every board at every speed for strategy, so a late wave with few survivors has the same weight as an early one.

The planner starts with the generator's proof and considers unique physical opening exchanges that improve the room or solve it. A second move, when needed, must satisfy the production solver. It retains one witness for each distinct combination of move count and usable grace. The timing test issues real drops and checks every tick against the canonical replay. Timed trials account for each measured release-to-commit latency. The scene is frozen and decisions are spaced beyond the seat grace window.

| Columns | Meaning |
| --- | --- |
| `ticks`, `aliveA`, `aliveB`, `aliveC` | Base A/B deadline and bots that have cleared this wave and all earlier waves. C uses the first row's deadline throughout. |
| `choicesA`, `choicesC` | Distinct net time costs beyond the first solution, summed over 24 boards. Use a common 180-tick decision time and subtract only grace earned before the final move. Divide the totals by 384 for choices per wave. |
| `saves`, `forks` | Individual speed and board pairs that clear A but miss B's deadline. Each save also runs at full thinking time through the simulation and replay checker. Forks count the subset with a losing two-move alternative and a winning two-move sweep. |
| `chains`, `replays`, `digest` | Chains encountered on representative proofs, count of successful replay comparisons including timed saves, and a deterministic digest of their final state hashes. |

The app contains only A. B and C survive as isolated reverse patches and control calculations in XCTest. To reproduce, run the following from the checkout root with Swift 6.0.3.

```sh
swift test -c release --filter PacingTests > /tmp/seat-pacing.log &&
python3 -B ci/pacing.py --compare /tmp/seat-pacing.log
```

The Python check applies each rejected implementation in a fresh temporary directory, verifies its distinguishing behavior, reverses the edit and compares every file with A byte for byte. The Swift run evaluates B's deadline without awarding gameplay credit for numerical points. C uses the first wave's budget on the identical move traces. The upgrade gate compares all row values and replay digests against the archive.
