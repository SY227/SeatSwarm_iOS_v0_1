# Build 4 decisions

## What counts as a happy rider

The checklist, lantern pips and spoken count use the currently seated riders. A rider meets the ticket goal when every required wish holds. Bonus wishes still influence comfort. A departure takes a rider out of the denominator until they board again. A dotted badge indicates a seat exchange in progress. Outline badges predict a legal hover. The ticket continues to show the committed count next to the forecast. A world change inside the confirmation window can change the outcome.

A tap selects, replaces or clears an inspection. A drag commits on release. VoiceOver users can choose the origin and destination using two activations. A two-finger tap undoes a swap. This keeps the paper note useful for comparing two riders without exchanging them. Inspection, zoom and sign visibility stay out of the recorded command stream. The most recent 1,024 readout changes can be reviewed in local ride metrics.

## Framing and controls

The [camera and sign comparison](camera-screening.md) selected the 76° treatment with overhead signs. Its projected silhouette met the minimum size without putting bodies in the aisle. The alternatives were evaluated as geometry models. Only the winning renderer ships. A crop node keeps the room inside a fixed, padded aperture at all zooms. The surroundings fill the rest of the landscape. This leaves the full-size paper controls available when pinching or focusing. The stage title is a noninteractive view limited to the top strip. Dismissing it releases input only after its removal.

Changing the layout invalidates an in-progress room's replay fingerprint. Build 4 preserves progression and settings. The legacy replay and Classic mode continue to use the original graph. A journey that cannot apply an old checkpoint restarts that room.

## Pacing

The tutorial deliberately takes one exchange. Applying a strict 1.5× ratio from a par of one would forbid the first increase to two. The [curve gate](../tools/check_curve.py) checks the one-swap onboarding separately, applies the adjacent ratio and two-swap step limits from Stop 2 onward, and checks the four-to-twelve swaps per minute band on every timed bus stop. A four-swap-per-minute minimum yields about 80% happy time with the original simulated reaction delays. The bus calibration band starts at 80%, while the greedy floor stays at 70%.

We kept the [failed inputs](evidence/v0.4/counterexamples.csv) from the first complete timed sweep. Their associated [command logs](evidence/v0.4/inputs.ndjson.gz) refer to the earlier layouts at commit `4219ab4`. Use that revision to replay those exact inputs. [Regression seeds](../tests/regressions/PlateauSeeds.swift) cover the separately observed cases from repeated legal exchanges at each change. The production commit guard and search depth stayed in place.

# Prototype 0.2 decisions

## What the player reads

The first room still starts with a talkative parrot and separated ducks. The first action can solve two complaints. The sun, the singer and passing scenery create a reason to look up from the bench. An ornament marks a reserved cushion. The cast keeps the original sixteen expressions. A selected animal remains the primary clue, even with music muted.

The new campaign reads one definition per stage. Seating geometry, scripted interruptions, partitions, tags and scenery live in the same document. Touch selection, the solver, VoiceOver and checks use the same graph. The six stops go from morning to night. The café offers six pairs split by little tea tables, the theater and concert use halves of raked rows, the reception uses two banquet benches, and the ferry uses pairs across the aisle. These layouts match the painted cushions. The round reception layout and counter stools in the proposal were simplified to keep touch spacing clear.

## Simulation and old saves

The clock still advances at 60 Hz. Input buffering is 9 ticks, seat grace 7, confirmation 12, coyote time for cancellation 15 and landing 24. The source of these values is [default.json](../tuning/default.json). The default guard protects both movers and the whole room. The optional free setting removes the guard. Momentum preservation remains enabled for hops. A warning leads the change by 144 ticks.

The old bus definition survives only for v1 replays and classic mode. Its initial data and timing are generated from the original JSON. Replacing them would break exact replay equality. Campaign replays bind to a stage fingerprint and the exterior flag. We removed the assumption that seat IDs know which row they belong to. Keeping a second mapping in the renderer would make sightlines and touch hit testing diverge.

In the early room trials the skunk could temporarily take the only useful view away from the cat. Stops now have an open view across both sides. [Failing seeds](evidence/Bus-regressions.md) and [the stage trials](evidence/P2-tuning.md) detail the bounded recovery findings, pacing changes and adjustments for each room. No thresholds were relaxed to clear the swarm.

## Motion and recognition

Two versions of the bus were compared with seed 227 on all eight routes, using geometry snapshots at the same ticks. The faster roadside stepped 2.43 pt at peak. The quieter one moves 1.18 pt, preserving strong parallax against the more distant orchard. The small telegraph dropped below 24 pt for 2,100 of the 7,200 warning ticks. The selected larger silhouette clears 24 pt on all 7,200. Under Reduce Motion a stationary preview still indicates the destination. The initial faster motion and smaller warning were removed. The [paired measurements](evidence/Exterior.md) document the test double and limits of this measurement.

## Time between stops

Both candidates for the five transitions used the same 844 × 390 scene geometry fixture, seed 227, no touches and a seven-second clock. The long fade allowed 285 of 420 frames with at most 10% shading. The shorter fade allows 372. The first café character moved up to 3.74 points per frame with the fast greeting and 1.33 points with the slower approach. We kept the short fade and slower approach. The alternative was removed after measuring [the two motion captures](evidence/Crossings.log). Reduce Motion keeps the positions fixed and retains the fade. These measurements describe the animation, not the refresh rate of a device.

The opening runs for 24 seconds. A tap skips the opening, a transition or the ending. The title and route remain provisional. Continue returns to the most recent unlocked stage. Returning to a completed stage can improve its best happy time. Summing the best happy ticks and dividing by the actual total duration prevents repeated attempts from weighting a short stage too heavily. The default threshold is 70%, inclusive. Both outcomes show the family together.

Each venue inherits the time of day of its illustration. The shared score keeps its playback position at a venue boundary. The music and effects controls are independent. The six ambient loops use the effects control. See [audio measurements](../tools/audio/README.md).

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

## Final review fixes

The first iPhone 17 Pro gallery showed that a front-row concert rider could sit partly behind the sensor opening. The center of the outside cushion moved from 165 to 252 art units from the left edge. The right side mirrors that reserve. The adjacent centers moved inward by 48 units. Replays were regenerated because positions belong to the stage fingerprint. The map and the painted story plates now share a width-fitted frame so a tablet keeps the outer landmarks.

The final hop takes 1.6 seconds to settle. VoiceOver used to take the classic restart path during that pause, which could take the same rider back to tick zero. Touch, spoken selection and the map gesture now all honor the pending campaign advance. Finishing a normal stage leads to its successor. The closing lanterns now rise above the family faces.

## v0.5 · D12 · Preview until landing

A legal drag over a seat displays an outlined count only if the exchange can finish under the current rules. The safety window is `confirmTicks + animTicks`, 36 ticks with the default tuning. A scheduled event or scenery change on the last tick is included. With fewer than 36 ticks left, a competing input, a buffered command or an outstanding undo, the ticket retains the current count and appends `→ ~`. VoiceOver reads the reason. Badges affected by the move stay pending. A fresh retarget can replace its own original move during the confirm window.

### S-C comparison

The report provides the totals for the 145 v0.4 failures. The original input traces were unavailable. The [replacement corpus](../replays/seeds/preview-v04.json) records 145 distinct single drops from the archived v0.4 layouts across 39 unchanged rooms, 86 with the guard enabled. There are 123 late drops and 22 mid-stop exterior changes with the guard off. Each record includes the tick, seed, guard, rider, target seat, previous forecast and resulting count.

Three temporary text formatters ran against those records. The numeric check compares the displayed numerator with the actual count, including numbers qualified as “maybe”.

| Display on a risky hover | Hovers showing an arrow | Numeric predictions | Wrong numbers |
| --- | ---: | ---: | ---: |
| A · outlined tilde | 145 | 0 | 0 |
| B · arrow hidden | 0 | 0 | 0 |
| C · dotted number plus “maybe” | 145 | 145 | 145 |

A preserves visible feedback and withholds the unsafe number. The comparison measures text output only. Player comprehension and visual clarity require H1.

`READOUT_SAMPLES=100000 swift test -c release --filter ReadingPreviewTests` replays the replacement corpus and checks fresh swaps across all 48 stops with both guard settings. Only numeric predictions count toward the requested sample size. Each is checked at landing against the committed rider, destination, and a direct count of seated riders whose mandatory requests are met. The prediction assumes release to the shown seat without a subsequent cancellation, retarget or independent gesture. If a numeric check fails the test writes a replay under `replays/seeds/`.

## v0.5 · D10 and D11 · Leaving the tutorial

### S-A comparison

Each candidate used 200 seeded trials (227–426) in a temporary bus model. The model checked adjacent seats and required wishes, applied the normal score and rider guards, and chose among visible improvements for a rider with a red sign. Each attempt took 90–180 reaction ticks plus 24 animation ticks. On 15% of attempts the rider targeted a different seat. A clear means everyone was happy at least once. Times below are medians, measured from the start of Stop 2.

| Candidate | Stop 2 par | First correct swap | First clear | Clears | Stops / lanterns |
| --- | ---: | ---: | ---: | ---: | ---: |
| A · replace the bus lessons in place | 2 | 2.76 s | 5.69 s | 200/200 | 48 / 144 |
| B · add three bridge lessons | 2 | 2.76 s | 5.69 s | 200/200 | 51 / 153 |
| C · bring two riders aboard after 30 s | 8 | 2.82 s | 2.82 s | 200/200 | 48 / 144 |

B inserted two-, four- and six-move lessons before the old eight-move stop. It tied A on the opening and would require migrating 47 existing stop keys and deciding how to round the rescaled 106.25-lantern ending threshold. C held two seats for Mum and Duckling, opening with two unhappy riders. The route took 1, 3, 2 and 2 moves across the four intervals. Only 196/200 trials cleared every interval. Its first easy win hid the original eightfold par jump.

A keeps all stage keys, the 100-lantern ending and the original six venues. The final bus pars are **1, 2, 3, 5, 6, 7, 8, 10**. The tutorial begins with the ordinary neighbour sign already green on the note. The one unmet wish names a particular neighbour, Mum. Stop 2 adds avoidance. Stop 3 introduces the window at one change of light. Stop 4 introduces the open view. Stop 5 combines those two and introduces quiet. Stops 6 and 7 add an empty seat and fresh air. Stop 8 reviews the lessons. Each later new wish has its own introduction and a rider note with a matching icon.

The timed bus cap allows fifteen seconds per par move. Stop 2 has no interruption. The first change in Stops 3 and 4 arrives after 30 seconds, with the usual 144 ticks of advance warning. This preserves tick-exact signs and replay timing. The 30-second two-swap lesson projects to 79.86% happy time in the full-cap timing model, which rounds to the 80% floor. Its lantern targets use the unrounded projection, floored to 79 and 74. The greedy floor stays at 70%.

[StageCurve](../stageio/StageCurve.swift) now checks every adjacent pair on load. Integer par can grow to the larger of the prior par plus two and 1.5 times that par. It also rejects a tutorial exit with more than two unhappy riders. [The independent curve check](../tools/check_curve.py) reconstructs the move counts from recorded drops and requires all 47 timed rooms to meet the pacing band.

Run the production-engine comparison with `swift test -c release --filter 'RampTests|NoviceTests'`. The [novice persona](../tests/properties/INV-61.swift) reads the actual ticket and hover previews and sends drops through the simulation. It records seeded first-correct times, first wins, wrong-seat attempts and how many seeds clear all eight rooms. These measurements leave the unaided human playtest open.

## v0.5 · D13–D21 · Room, feedback and release

| Decision | Chosen behavior | Evidence or remaining check |
| --- | --- | --- |
| D13, D14 | Use side markers. Pan to the rider in 250 ms. Use 22 pt as the minimum sign height on SE, ×1.25 on iPad. | [S-B and S-D comparisons](zoom-screening.md). Two misreads in H1 trigger a 26 pt trial. |
| D15 | Show only the stop title at entry. Keep the verb on the note through the first commit. Demonstrate the motion once after four idle seconds. | Test the first swap and its timing in H1. Reduce Motion suppresses the moving duplicate. |
| D16 | Restore the prior state and replay prefix. Consecutive overlapping drops form one undo group. Store the last 32 groups. Keep restart inside pause. | [Hash and depth checks](../tests/regressions/Build5Undo.swift) and the simulator action sequence. |
| D17 | Let faces, poses, audio and scenery support visible signs, a note and one numeric ticket. | [Amendment A1](../production/poteto-production-os.md). |
| D18 | Enable a free archive and album only with `-dailySeat`. Use UTC days from January 1, 2026 and save album moments locally. | [Generator](../stageio/DailySeat.swift). No expiring rewards, push requests or streak penalties. |
| D19 | Preserve the standard free bus chapter and local $5.99 test product. Exclude purchase logic with `SEAT_ARCADE`. | A second native compile checks the conditional source. Store transactions require separate validation. |
| D20, D21 | Keep the existing campaign and Relax option. Defer unhurried play and all new venues and rule types. | [Content check](../ci/scope.py). Revisit after the human gate. |

The static second stop has only its opening challenge. The previous swarm reported zero opportunities and zero recoveries even when every minimum-swap run solved it. The S2 check now requires a first solve within 30 seconds on at least 95% of seeds for a static room. Rooms with disruptions retain the original return metric. `make static-room` reruns the previously failing case using both guard settings.

## Build 6 · Every Seat Counts

D22 preserves the bundle ID and save container while shortening the public title to Seat Swarm.
D23 revises INV-18. A valid move can make someone unhappy. The readout, sound and undo explain the outcome. Historical traces may request the old contract, whereas live play always uses advisory feedback.
D24–26 remove the four locked slots and the departed rider reservation. Slots are the only hit targets. Returning passengers choose a free seat near the entrance. The conductor stands behind the cab partition.
D27 uses a human timing sample for awards. Stop 2 now has a one-minute cap. At par two its full-cap pace is two moves per minute. The teaching exception takes precedence over the previous four-move floor.

D28 enables Daily Seat and the album by default. D29 keeps a top strip for narrow windows. D30 requires confirmation before a restart or replacement of a checkpoint. D31 returns from a crossing to the map. D32 keeps feedback and chains independent from lanterns. D33 uses Dog, Bunny, Cat, Mum and Duckling. D34 caps story text. D35 preserves the six existing venues and sixteen rule kinds. D36 requires human playtests before external testing.

The static second lesson's pacing measurement uses the solver's elapsed time through the last five seconds of settlement, as the app ends the stop early. The separate clock cap remains 60 seconds. Other timed rooms use their full interval. This keeps the 47-room pacing requirement, with the first tutorial as the only exception.

## OST v2 · A Seat in the Song

- **D37.** Write the new entry phrases from the unmodified `TUNE` rows requested in the score brief. Build 6 reverses three of the six entry pairs during synthesis. The decoded leads and stings match that transformation. Keep those recordings and show the two orders side by side on p.26. A new lead requires a matching sting. See the [phrase audit](evidence/ost-v2/phrase-audit.md).
- **D38.** Keep the playback rules on p.28 distinct from the proposed priority order. The existing frown exceeds chain3 by 9.567 dB RMS. A generator gain of 0.24 keeps both wooden notes at the same length and measures −28.123 dBFS, between chain3 and the stamp. Adjusting only player volume leaves the file too loud. Shortening to 249 ms changes articulation. Retain A only for LT-2. [Trials and removal records](ost/audition/README.md).
- **D39.** Maintain an immutable installed reference and a separate 71-row audition sheet. Require three completed take records and a verified kept hash for each changed score file.
- **D40.** Route through the existing event code. The album adds no sound. The completion ticket owns the stamp. Daily Seat uses its venue.
- **D41.** Derive energy from the parts and pulse specified in each prompt. Count the shared concert bass and drum once when exporting layers. [Assignments](ost/parts.csv).
- **D42.** Place the conductor behind glass. Reuse the existing six venues, 48 stops and character arcs. Keep the English moment to 12 words or fewer.
- **D43.** Print 六隻茶杯 on p.8. Begin the complete Chinese sentence on p.26 with 在. Check text geometry on every export.
- **D44.** Preserve the original music, effects and app manifest. The candidate master stays outside the app until the device listening decision. Any replacement requires a passing installed sheet and the applicable listening evidence.
- **D45.** Keep the title Seat Swarm. Add no music UI to play. The separate reader is an offline production tool.

## OST v2 integration · The recorded takes

- **D46.** Simon chose the performed Build 6 order on December 16, 2026 for the Suno material. Use the [actual prompts](../assets/ost-v2/input/suno-cues.md) and the recorded version on p.26. Café descends D5 B4 G4, wedding climbs B4 D5 F#5, and concert descends G5 B4 G4. LT-8 must establish whether those notes are audible in the takes. D37 remains part of the original score history.
- **D47.** Resolve a typed, hash-checked 22-row [selection](ost/integration/manifest.json) at build time. The three isolated trials each cleared zero v2 installations. Keep A, with zero installed edits and zero runtime changes. B added a lookup without admitting more tracks. C1 rendered 22 proposals and resolved playback durations, but earned no listening sign-off. Keep those masters separately for review. [Trial records](evidence/ost-v2-integration/swarm/).
- **D48.** The 22 v1 files remain byte-identical and outside the app in the [fallback set](../assets/ost-v2/v1/). The player reads only the resolved Drive. An absent candidate restores the affected set at build time. A bad or missing v1 file stops the build.
- **D49.** The 13 shared layers must decode to exactly 3,072,000 samples per channel at 32 kHz. Opening and the bus sting are tested together. Each ending loops alone. Constant file duration preserves the loop clock. LT-10 checks musical phase and the perceived pulse.
- **D50.** Recalibrating D-major energy on the 16 matched originals yielded a floor of 0.75754. Only cue 20 cleared the share and key tests. Keep the others open for Simon’s hash-bound LT-7 judgment. No pitch change.
- **D51.** Start from MP3, extend only with material from the same take, use only the final bar for padding, and apply the 9 ms edge ramp. No tempo change. [Per-cue edits](ost/integration/recipes.json).
- **D52.** Cut each four-second sting from its conformed lossless lead at the game’s entry offset. Keep the 2.80–4.00 s settlement tail. A lead and its sting change source together.

## Build 7 · Day-one unlock

- **D53.** Simon’s December 16, 2026 decision confirms D19. Launch with stops 1–8 free and a single non-consumable Full Journey purchase for stops 9–48. The US target is $5.99. Keep the existing product identifier in [Journey.storekit](../config/Journey.storekit).
- **D54.** Develop on `day-one-unlock` from `ost-v2-integration` at `bfba558`. Preserve the game audio, OST files and manifests. Simon controls merges and submission.
- **D55.** The bus route, Daily Seat and its entire archive, the album, Settings and accessibility options stay free across upgrades. Earned stickers and stamps stay visible after revocation. New awards still require their original gameplay goals under INV-96.
- **D56.** Present the ticket before entering a paid stop. Use the existing harbor and ticket artwork. Show “Unlock full journey” until StoreKit supplies a localized display price. Keep Restore purchases and Back to map available. Do not prompt again on return to the map.
- **D57.** Use one [entitlement](../stageio/DailySeat.swift) for entry. Release starts free and reads verified ownership. Debug defaults to preview unless launched with `-store`. Arcade bypasses the store. An empty restore or failed lookup preserves verified ownership. A verified revocation locks future paid entries and leaves progress intact.
- **D58.** Family Sharing remains off in the local configuration. Simon’s storefront decision stays open on the [App Store Connect checklist](AppStoreConnect-day-one-unlock.md).
- **D59.** Simon performs the [nine-step sandbox pass](evidence/day-one-unlock/device-pass.csv) on his own iPhone using Release. Record the tested build, iOS version, date and result. This pass replaces outside testing for this iteration. Submission remains on hold until the automated gates and device pass are complete.

### Variant selection

A minimized runtime changes by retaining Boolean access flags. Its [preflight](evidence/day-one-unlock/swarm/A-preflight.log) rejected the old ownership policy under INV-133/141. B introduced the typed policy but retained the original card. Its [preflight](evidence/day-one-unlock/swarm/B-preflight.log) rejected the missing D56 ticket layout. Both variants were excluded at the first failed requirement. C adds a dedicated ticket with explicit actions and room for large text. C passed the hosted StoreKit and layout checks and was kept. D59 remains open. The [trial records](evidence/day-one-unlock/swarm/) preserve the alternatives.

## Build 8 · Clarity and polish

- **D60.** The unselected note opens with “Make everyone happy”. Browse unhappy riders first, then those away from their seats and finally happy riders. Within a group, keep cast order. A tap selects the same rider in the room. Hold row order while dragging or scrolling.
- **D61.** Keep lanterns based on the first all-happy tick for current runs. The existing legacy log fallback remains. Dots on the ticket mark the recorded route’s par. Punches show standing moves. Print the numbers at completion. There is no move limit.
- **D62.** Rewinding a move also rewinds its punch. The ticket and VoiceOver share the same receipt.
- **D63.** Use typed neighbour links for simulation, the ring and the spoken positions. A shared table takes precedence when a pair also shares a bench. Sound reaches out to a second hop.
- **D64.** Trace only the selected or hovered seat’s reach. The stitches have no hit area. Dashed outlines show earshot for a quiet wish. Reduce Motion keeps the outline static.
- **D65.** Name the direction of the link in the selected rule and the spoken seat. Use the first company demonstration to teach the ring.
- **D66.** Retain wedding links directly between rows. The [geometry tests](../tests/properties/INV-146.swift) count 32 such pairs. A front sightline by itself does not confer adjacency.
- **D67.** Keep the original 48 stops, solver routes, unlock, audio assets and product configuration. Compare the [frozen timing fit](evidence/build8/lantern-fit.csv) with the [independent results](evidence/build8/lantern-holdout.csv). Test both StoreKit runtimes and measure the concert and stress room separately. Use the [Release worksheet](evidence/build8/device-pass.csv) for remaining judgement.

### Three clarity variants

[Preflight logs and patches](evidence/build8/swarm/) record the decision before retirement. A alone passed all seven clarity lints and all four presentation checks. B preserved the list and selection but introduced a live move numeral, violating INV-56 and CL-2. C eliminated the list, the standing-move display and the selection ring. Its quieter interface excluded non-selected riders from the note and lost the list’s accessibility path. All three share the identical PlayWindow calculation. B and C failed mandatory preflight before frame timing or player testing, so no timing, word-count or hardware advantage is claimed for either. Keep A. Simon retains the choice of an explicit live numeral in a later design revision.

## Build 9 · Release verification

- **D68.** Feed the concert and stress recorders SpriteKit frame timestamps and the corresponding tick. Keep the simulation’s catch-up cap independent of the recorded interval. Include the concert reset in the profile.
- **D69.** Log rendering, layout, audio preparation, landing and update work using paired signposts. A span over 2 ms carries start, end, stage tick and thread. Count a long frame as explained only if one main-thread span covers at least half the interval.
- **D70.** Prepare poses, glyphs, status and preview textures, reach rings and scenery at entry. Retain the current room’s references. A fingerprint check avoids new uploads on a same-stage restart. Chain spark positions use the scene clock and a fixed pool.
- **D71.** A single pending room observation can be overwritten. Deliver discrete rider, world and landing events separately. Create banks and stems before advancing the room. Drop an ordinary cue if it reaches playback more than 150 ms late and count it. Keep the music and final swell.
- **D72.** Require iOS 26.2 with Xcode 26.2 and the newest compatible installed iOS and Xcode from 26.6 onward. The iOS 26.5 diagnostic accepts only a verified FB22237318 failure before a purchase. A missing runtime blocks the check. No retry can replace a failed observation.
- **D73.** Adopt option A. Stop 9 keeps its gold threshold at tick 1,201 and declares the street change at 1,200. The scripted player often samples an already-happy room one tick after its wait loop. The player can be happy earlier. The only permitted statistical exception requires a matching change and at least one quarter of the held-out runs tied at the cutoff. Stops 17 and 37 already have pre-change cutoffs on scripted ticks. Their typed declarations apply only to the exact frozen inputs. Both still have to meet the ordinary bands.
- **D74.** Describe quiet as “Wants quiet (no chatter within two seats)”. Limit directions on the rider list to six direct rules and quiet. Identify the par dots in words. Numeric progress stays on the existing happy count.
- **D75.** Use 0.9.0 (9), with the same bundle, non-consumable, local US price, Family Sharing setting and save container. Paid access begins after stop 8. Daily Seat, archive, album and settings remain free.
- **D76.** The branch is for testing. Require RG-1 through RG-5 on one revision and both signed worksheets for release. Simon retains the merge and App Store submission.

### Rendering variants

[The comparison record](evidence/release/swarm/README.md) includes trial overlays, the removal check and original measurements. A retains stage-specific textures while playing. B adds an early background decode and UI barrier. C adds a 4,152,280-byte uncompressed atlas to the source assets. Compare the maximum observed concert interval across three runs only after all six performance and replay invariants pass. Use peak resident memory for a tie. If none qualify, keep A as the provisional implementation and hold release.

## Build 10 · Release foundation

- **D77.** Full Journey has one settlement owner. A verified matching transaction is applied before acknowledgement. Launch, updates, refresh and checkout share the same task per transaction. Variant A has one app finish site. B requires launch synchronization and leaves two recovery paths open. C lets the observer erase the defect. [Study and deletion checks](evidence/build10/swarm/passstore/README.md).
- **D78.** On the simulator, report the SpriteKit wall interval beside the main thread’s CPU time. Count every interval, including between callbacks. Merge overlapping work on that CPU timeline. Report host-pause count and longest gap separately. The name describes a measurement category and cannot establish that the hypervisor caused a particular delay. Physical iPhone traces retain the original wall-clock limits.
- **D79.** Capture render preparation through the final SpriteKit callback, including actions and physics. Preserve phase, tick, thread and nested job intervals in FrameWork.json.
- **D80.** Scope cancellation to matching workflow, event and ref for pushes and pull requests. Keep independent manual and scheduled runs. [The migration job](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50192231088/job/154792230453) retired the old ungrouped Build 9 pushes on release-ready.
- **D81.** The gallery is generated by the simulator on the last code revision. A later evidence-only commit must pass the same gates and source hash.
- **D82.** Retain 0.9.0, increment the build to 10 and retain the original bundle, purchase, price, Family Sharing and free access. No campaign or tuning changes are authorized until the foundation is green.

## Build 10 · optional rides

- **D83.** [Phase 1 passed on 7049424](evidence/build10/7049424/checks.json) before the mode work started. Allow only the recorded new mechanics and presentation changes. Keep every campaign definition, preference, award threshold, installed track and purchase setting pinned.
- **D84.** A new run draws one seed. The selected venue supplies its own cast, wishes and floor plans. Each wave must have both a bounded solver witness and a timed replay before the controller receives it. Retry reuses the seed. Bus becomes free at the end of stop 8. Full Journey enables all venues. Best cleared waves stay local.
- **D85.** The [pacing comparison](evidence/build10/swarm/pacing/README.md) measures six venues and fixed decision speeds. A single exchange making at least three riders happy prints a Ripple Stamp or extends a Rush wave once. The clock spends time even when an exchange is undone. The tuning keys are `rushOpeningSeconds`, `rushFloorSeconds` and `rippleGraceTicks`. These affect only the optional Rush clock.
- **D86.** The Par Stamp requires a solver-backed move target and no rewind. Count actual undo use separately from the rewound replay. Each venue has one opt-in Remix. Verify an input trace across all its events and use the proof length for the ticket. Exiting either mode leaves the previous campaign checkpoint alone.
- **D87.** The first weekly theme begins on UTC day 351 of 2026, counting January 1 as zero. Existing dates keep their exact boards. A theme adds a compatible wish to a deterministic rider. Each date still passes replay validation. Completed themes stay in the local album.

**Swarm 2 decision.** Keep A. In the [source preflight](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50248520717/job/154977950582), all 192 simulated riders cleared wave 8. By wave 12, 114 remained with Ripple and 98 without it. Variant B also failed the no-numerals rule. Variant C left all 192 playing through wave 16 and offered 66 distinct extra time choices across 384 boards, versus 169 with A. The [measured curve](evidence/build10/swarm/pacing/curves.log) records 127 saves, including 120 with a same-length alternative. B and C are retained only as test controls and [reversible patches](evidence/build10/swarm/pacing/README.md).

## Build 10 · motion, music and keepsakes

- **D88.** Derive Dog’s collar lantern, Bunny and Cat’s shared ribbon and Duckling’s paper boat from the existing v1 story stamps. Each arrival can be skipped without losing its story. A fixed rail in the next venue stays behind the seat layer and travels with the same camera. The album has no duplicate source of story progress.
- **D89.** Diegetic feedback uses one typed conductor for six contacts. The intensity keys are `hapticLift`, `hapticHover`, `hapticLand`, `hapticRipple`, `hapticFrown` and `hapticStamp`. Anticipation and follow-through use `liftFrames`, `liftPressMilli`, `swapRise`, `displacedDip`, `landFrames` and `landPressMilli`. Motions follow accepted input on the same frame. Reduce Motion retains linear travel. Muting or replaying suppresses both preparation and output.
- **D90.** Modulate the approved layers on the existing audio thread. Keep the latest-snapshot mailbox, cue pool, duck settings and input deadlines. Check gain and phase transitions separately from the device listening pass. The current masters remain installed until Simon approves replacements.

**Swarm 3 decision.** Keep A. The [three-control study](evidence/build10/swarm/feel/study.log) ran 336 releases per implementation. The first motion sample followed the command by one tick and all commits occurred at +24. All four trace digests matched in A, B and C. A stayed clear of neighbouring ring envelopes at every modeled landing. B compressed the silhouettes too far and introduced possible intersections. C left the lift static and delivered only one feedback type. [The study](evidence/build10/swarm/feel/README.md) separates these modeled outcomes from real touch and listening quality.

**Album compatibility.** The first hosted check on 913a71c rejected two extra section headers on all three widths. Keep one chronological collection of awards, personal bests in venue order and weekly stamps newest first within the existing Journey stickers section. No StoreKit tests or purchase conditions changed.

## Build 11 · December 18, 2026 · soundtrack installation

- **D91.** Install the 22 conformed AAC edits from `assets/ost-v2/v2/` under their original Drive names. Copy the exact bytes and change only their SHA-256 entries in the manifest.
- **D92.** Keep the byte-identical v1 bank outside the application. A temporary restore must reproduce all 22 original hashes and the original manifest. See [rollback](Verification-OST-v2-install.md#rollback).
- **D93.** Simon Yam’s December 18 request authorizes installing these [specific edits](evidence/ost-v2-install/approval.json), superseding D90’s hold for this set. Simon retains LT-7 through LT-11 and every D36 decision. The automatic key check left 21 edits for review.
- **D94.** Keep the music band of −24 to −22 LUFS, peak ceiling of −6 dBTP and duration error below 45 ms. Each channel must meet its wrap limit and the final 3 ms must be at or below −45 dBFS. Each transition must correlate above 0.6 with the venue lead.
- **D95.** Retain Build 10’s playback policy unless a measured alternative clears every gate and improves the transition. Preserve cue deadlines, the frown guard and the existing player pool.
- **D96.** Use the proposed 0.9.0 (11) for this candidate. Keep the product, bundle and price unchanged. Simon makes the release decision.

**D95 transition study.** Keep A. In the [seven-route PCM comparison](evidence/ost-v2-install/swarm/study.log) the largest change between adjacent 50 ms windows was 8.563 dB for A and C. B raised the lowest window by 1.165 dB, but its largest jump reached 10.802 dB. C improved the mean call margin by 2.831 dB and the frown margin by 2.120 dB without improving hand-offs. A wins that tie and preserves the verified playback code. B and C exist only as controls for disposable builds. The listening pass should pay particular attention to frowns under busy passages.

## Build 12 · December 18, 2026 · Release fixes

- **D97.** When a landing makes the room happy, send the frame’s queued audio commands together. Keep the original request times and admit them in order. Resolve same-frame preemption before asking a decoder to play. Keep the two-voice policy, deadlines, music preset A, v2 assets and v1 rollback files. [Timing evidence](evidence/build12/README.md) covers the 95.368 ms Rush failure.
- **D98.** Require an active, verified entitlement and a matching published unfinished purchase before an update can claim a new finish. Apply revocations immediately. Recheck the shared owner after the asynchronous queue scan. Keep the checkout and teardown observers independent of acknowledgement.
- **D99.** Prepare a newly attached game scene through its first presentation before advancing the simulation. The first render is timed in entry, and a restart on the same scene retains its continuous clock. Ship this candidate as 0.9.0 (12) with unchanged store identity. Simon retains D36 and the submission decision.

## Build 14 · December 18, 2026 · Release checks

- **D100.** Keep rider selection immediate and let the existing frame update publish the final sheet. Preserve synchronous presentation for VoiceOver, paused views and the warm-up audit. Log slow frames with their largest named CPU spans. [Frame 334 and control N4](evidence/build14/README.md) document the trigger.
- **D101.** Build the scripted input path only for the simulator and require the explicit tour argument. A reuses the verified Concert product. B and C use the same build directory as Concert on their respective runners. Retain every sample, player hash and deadline. Require 21 distinct, in-budget profiles from the same revision.
- **D102.** Append a Bus Rush wave, Wedding Remix and a café keepsake postcard to the simulator tour. Record all 16 Release JPEGs together, with the same source fingerprint. Temporary preview data stay in the tour.
- **D103.** Move directly to 0.9.0 (14) with the same bundle, store product and pricing. Pin the Build 12 inventory and the four reviewed Swift files. Simon retains D36, merge and submission.

## Build 15 · December 18, 2026 · Concert and checkout

[Concert 3](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50422652019/job/155576482025) failed on frame 11424. At tick 11760 the stage lights switch sides. Cat loses the open view, four rider rows move and one lantern changes. The [three original intervals](evidence/build14/follow-up/concert.json) took 6.106, 7.328 and 34.789 ms of app CPU. The third spent 6.201 ms ordering rows, 8.261 ms updating the ticket and 13.869 ms drawing ticket ink. Prepare two small vector faces per lantern, switch only changed riders and place displaced rows by center. Test all 256 masks and the original 5/8 to 4/8 change. Keep the complete measurement window and 33 ms maximum. Fresh simulator measurements are required.

[StoreKit 27.2](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50422652019/job/155576482148) passed 8/9. The second full suite logged a completed finish in testRestoreOwned but never observed a stable empty queue in the purchase helper. That log cannot identify the remaining item. The same owner now checks a verified direct sale against the queue after finish. Only if the identical verified, unrevoked purchase is still present at every read over 1.008 seconds may the owner finish the latest matching receipt once more. A queue miss, changed key or pending approval ends that path. There is no second purchase. Eleven Swift test-double scenarios exercise this behavior. They confer no credit toward the two mandatory 9/9 simulator runs. The original assertions, approval mutation and device gate stay intact.

## Build 16 · December 18, 2026 · Final Concert transition

[Frame 14193](evidence/build16/README.md) exceeded the CPU limit when the ride ended. Prepare the full-width Hint before Undo disappears, preserve VoiceOver order and reuse the celebration actions. Keep all 17,671 historical samples in the original artifact. Retain the original limits, the gameplay clock and the StoreKit implementation verified on both required runtimes in Build 15.

## Build 17 · Reduce repeated frame work

The [baseline](evidence/build17/slow-frames-before.md) includes nine Concert and nine Stress profiles. Across 160,888 Concert intervals the controller entered the note, list and ticket on every frame. Only 108 intervals bound new rows. We compare the visible state before touching those controls. A deferred scroll refresh, room change or drag completion can still force a refresh. Entry prepares counts, text, controls and reusable textures. Idle layers update their geometry when the placement, seats, motion or camera changes. Rendering, timeline samples and both clocks keep running. Time between callbacks remains charged to the app.

The profile receipt authenticates the installed binary before grading. Concert and soundtrack verdicts remain independent, and each failure is blocking. The complete 33 ms maximum, 16.7 ms p95 and all 21 distinct trials remain required. The summary job writes the measured report into its checkout and uploads it even on failure.

### D104 · Preserve preferences and ownership on a confirmed restart

Continue prefers an unlocked paused stop. Keep my progress is the safe confirmation choice. Start over first records an atomic, checksummed journal entry so launch can complete a reset interrupted between writes. Restart returns to Play on the menu. No purchase operation is invoked. The setting that hides the album stays unchanged.

### D105 · Teach one real move

The first ride follows the current seats. Moving Duckling next to Mum earns the success message. Legal alternatives remain available. With Hints off the path stays off. Reduce Motion replaces travelling marks with a stationary trail and ghost. Spoken actions still use real seats. Undo and replay restore guidance.

### D106 · Show progress without changing the clock

The top ticket announces happiness, distinguishes an upcoming change and fills with actual settling. A broken stretch drains the fill. The last two seconds of an approaching side change use the existing timeline. The result button names the next destination when space permits. Settling still takes four seconds on the tutorial or five elsewhere, followed by the same 0.32 second hold.

### D107 · Show the side a wish needs

View-side windows follow the current scenery. Gold rims identify valid seats and a crossed window explains the wrong side. The Dog note depends on a genuine sightline rule and seats with a front row. The current campaign has eight theater and eight concert stops with this property. The bus has none.

### D108 · Share the bus music bed

Menu, map and settings share the base-bus loop. The synchronized stems enter over 0.38 seconds on boarding. The opening still pairs opening with sting-bus, and both ending themes carry into the first return to the menu. This revises routing only. All 162 audio files, both banks, the manifest and D93 remain unchanged. Simon retains the on-device listening decision.
