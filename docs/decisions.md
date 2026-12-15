# Decisions for prototype 0.1

The working title and animal cast come from the supplied manifest. The build has one bus. The art extends the supplied character sheet and bus concept into a new painted background, sixteen isolated expressions and an app icon. Seat locations follow the two visible five-cushion benches. The upper bench faces the windshield. The lower bench sits behind it. Horizontal neighbors share a bench. Both outer columns are windows.

## The first move teaches two rules

Seed 227 puts the owl within two seats of the singing parrot and separates the ducks. Exchanging the owl and duckling solves both at once. There is no script that forces a starting move. A longer pause brings up soft light on a helpful pair when a single exchange can improve the room.

| Passenger | What matters |
| --- | --- |
| Cat | A window on the lit side is a need. Clear air and a view past the dog are wishes. |
| Owl | Avoids the noisier bench and chatter within two seats on the same bench. |
| Parrot | Likes company and produces chatter. |
| Skunk | Likes company and produces scent in adjacent seats. |
| Bunny | Needs clear space on each adjacent cushion. |
| Duckling and parent | Each needs to sit directly beside the other. |
| Dog | Likes company. A dog immediately ahead obscures the cat's view. |

A need weighs twice as much as a wish. The guard checks both moving passengers and the sum of all seated ratings at the same tick. With a constant seated count this is equivalent to checking the mean. Undo and door events bypass the guard. A new environment clears previous undo snapshots so that undo never returns a departed rider.

## Why the lighting changes at stops

Stress tests found a position where a reserved window and the sun direction forced a four-swap detour. One example occurred after the skunk stepped out. The final rule treats the stop as a canopy. Both windows receive diffuse light until the missing passenger returns. A warning at the door precedes the change. Affected exchanges give way to the stop. The full milestone run subsequently found zero unresolved searches. See [the regression suite](../tests/regressions/) and [milestone results](../swarm/reports/milestone.md).

## Input timing

The animation overlaps the grace period. The old seating remains authoritative until the landing tick. Taps and drags outside the previous pair can begin a second independent exchange. The animation carries a limited amount of release velocity.

| Profile | Confirm / cancel | Landing | Second-seat retouches honored out of 22 | Decision |
| --- | --- | --- | --- | --- |
| V1 | 12 / 15 ticks | 24 ticks | 15 | Default for human testing |
| V2 | 7 / 9 | 18 | 9 | Faster, with fewer successful corrections |
| V3 | 18 / 21 | 30 | 21 | Most forgiving, with a half-second landing |
| V4 | 12 / 15 | 24 | 0 | Append behavior lost the rapid retouch trials |

V1 retains a 400 ms landing, 200 ms confirmation and 250 ms cancellation. It preserves six more second-seat corrections than V2 across these specific trials. All four profiles use one implementation and remain reproducible for comparison until the planned human trial. [Read the matched runs](../swarm/reports/variants.md).

## Scope of this build

The selected engine, title, guard, orientation and no-recap ending are the manifest's working defaults. Morning light warms toward evening, leaves change color, and a synchronized music layer fades in when the room is content. These are changes within the same ride. The local replay captures the seed and logical inputs. Render-only idle motion, finger velocity and the sound mix are outside the simulation hash.
