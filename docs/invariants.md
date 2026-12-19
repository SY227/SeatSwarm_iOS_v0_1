# Invariant register

The links open the corresponding Swift tests. The application also checks its live scene for labels under the QA launch flag. The solver and swarm exercise reachable samples. Only tested positions carry a result.

| ID | Contract | Test |
| --- | --- | --- |
| INV-01 | One occupant per cushion | [INV-01.swift](../tests/properties/INV-01.swift) |
| INV-02 | Occupant and location agree | [INV-02.swift](../tests/properties/INV-02.swift) |
| INV-03 | Every passenger accounted for | [INV-03.swift](../tests/properties/INV-03.swift) |
| INV-04 | Every slot may hold a rider. Departures free the seat immediately (D24–25) | [INV-04.swift](../tests/properties/INV-04.swift) |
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
| INV-18 | A drop reports the change in satisfaction and always lands (D23). Legacy replay compatibility only | [INV-18.swift](../tests/properties/INV-18.swift) |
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
| INV-52 | At least 47 rooms (static lesson uses actual solve plus settle time) meet the 4–12 swaps per minute pace goal. INV-60 replaces the tutorial exemption | [Curve](../tools/check_curve.py) |
| INV-53 | The persistent note lists ordered wishes or Today | [Readout](../tests/properties/INV-44.swift) and [selection](../tests/regressions/LiveReadoutTests.swift) |
| INV-54 | The ticket and pips count riders meeting every required wish | [Pips](../tests/properties/INV-44.swift) |
| INV-55 | Grayscale badges differ by shape and luminance | [Simulator audit](../app/Debug/Tour.swift) |
| INV-56 | No SpriteKit numerals. Only the completion ticket has a numeric live readout | [Boundary lint](../lint/check.py) and [hierarchy](../app/Debug/Tour.swift) |
| INV-57 | Interactive controls keep an eight-point gap from the clipped room | [Measured frames](../ci/frames.py) |
| INV-58 | A legal preview predicts the next happy count in the absence of disruption | [Hover checks](../tests/properties/INV-44.swift) |
| INV-59 | Entry releases input after the banner disappears. Modals pause the simulation | [Frame audit](../app/Debug/FrameAudit.swift) and [input guards](../tests/regressions/LiveReadoutTests.swift) |
| INV-60 | At every step, next par ≤ max(previous + 2, floor(1.5 × previous)). At most two unhappy riders at stop 2 | [Load-time rule](../stageio/StageCurve.swift) and [counterexamples](../tests/properties/INV-60.swift) |
| INV-61 | At least 90% of 200 novice seeds solve all eight openings. Median first correct action at stop 2 ≤ 15 seconds | [Novice](../tests/properties/INV-61.swift) |
| INV-62 | Introduce one new required icon at a time over the baseline neighbour sign | [Lessons](../tests/properties/INV-60.swift) |
| INV-63 | Every numeric landing prediction agrees with the resulting count | [Preview property](../tests/regressions/ReadingPreviewTests.swift) |
| INV-64 | Exterior changes through the landing tick prevent exact predictions | [Boundary tests](../tests/regressions/ReadingPreviewTests.swift) |
| INV-65 | Show one gutter marker per clipped unhappy rider. Tap to centre | [Geometry](../tests/regressions/OffscreenTests.swift) and [taps](../app/Debug/FrameAudit.swift) |
| INV-66 | Sign height ≥ max(22 pt, 42% of rider), ×1.25 on iPad. Distinct badges survive reduced resolution | [Signs](../tests/regressions/SignBudget.swift) and [art](../app/Render/Gameplay/RuleArt.swift) |
| INV-67 | Width in safe area is 55–65% on iPhone, ≥64% on SE, 60–72% on iPad. Controls keep an 8 pt gap | [Frames](../ci/frames.py) |
| INV-68 | Five concert minutes after 2 seconds of warm-up. p95 ≤16.7 ms, peak ≤50 ms, ≤1 frame over 33 ms per minute | [Intervals](../ci/performance.py) |
| INV-69 | Sign placement p99 ≤1 ms for ≤12 riders. Cache stable geometry | [Layout budget](../tests/regressions/SignBudget.swift) |
| INV-70 | Keep the drag instruction on the note until the first commit | [Onboarding](../tests/regressions/ReadingPreviewTests.swift) and [frames](../ci/frames.py) |
| INV-71 | Restore exact pre-gesture hash at least five levels deep. Hint and undo stay outside play | [History](../tests/regressions/Build5Undo.swift) and [frames](../ci/frames.py) |
| INV-72 | Up to three calls at once. Protect stamps and reduce music by ≥6 dB within 80 ms | [Allocator](../tests/regressions/VoiceAllocatorTests.swift) |
| INV-73 | Daily puzzles repeat deterministically, with a unique signature and a guarded solution in 6–12 moves | [Daily tests](../tests/regressions/StageUniquenessTests.swift) |
| INV-74 | No penalty for missing dates, purchase during play, timed rewards or notification request | [Policy](../stageio/DailySeat.swift) and [lint](../ci/evidence.py) |
| INV-75 | Version and build match the changelog. Each gallery image and its build fingerprint verify | [Manifest checks](../ci/evidence.py) |
| INV-76 | No stray opaque components outside vehicle layers | [Island check](../ci/islands.py) |
| INV-77 | Named riders, signs, gutter controls, note and ticket. Custom actions commit a swap | [Simulator](../app/Debug/FrameAudit.swift) and [H3](Playtest.md) |
| INV-78 | The note stays out of play at four sizes through AX5 | [Frame audit](../ci/frames.py) |
| INV-79 | Seat Swarm is the public title, SeatSwarmKit is the package | [L1](../ci/build6.py) |
| INV-80 | Every seated rider can go to every other slot | [SW-1](../tests/regressions/EverySeatTests.swift) |
| INV-81 | Slot, hit and render inventories agree | [Scene inventory](../app/Debug/FrameAudit.swift) |
| INV-82 | Each release lands or gives one cancellation or outside cue | [Release table](../tests/regressions/LandingFeelTests.swift) |
| INV-83 | No departed seat is held. The closest free slot receives the returning rider | [Returns](../tests/regressions/EverySeatTests.swift) and [races](../tests/regressions/ReboardingRaces.swift) |
| INV-84 | Completion earns bronze, first all-happy time sets silver and gold at human speed | [Survey](../tests/properties/INV-84.swift) and [calibration](lanterns.md) |
| INV-85 | Every physical-device interval over 33 ms overlaps a named interval. Record all unattributed gaps | [Trace import](../ci/device_trace.py) |
| INV-86 | Daily Seat has at least four families, distributed over rolling years, and seven par values | [Calendar](../tests/regressions/StageUniquenessTests.swift) |
| INV-87 | A strip above the board covers even zero-width side gutters. Minimum marker size is 22 pt | [Narrow view tests](../tests/regressions/OffscreenTests.swift) |
| INV-88 | One request is insufficient to restart. The primary action keeps play | [Flow](../tests/regressions/BuildSixTests.swift) and [controls](../app/RideController.swift) |
| INV-89 | Back works on the crossing, keeps awards and returns to the map | [Transition checks](../tests/regressions/Lantern6Tests.swift) |
| INV-90 | The first appearance of a wish presents a pulse and a four-second idle demonstration | [Lessons](../tests/regressions/LandingFeelTests.swift) |
| INV-91 | Introduce one new required idea per stage over a shared baseline and teach one family at a time | [Stages](../tests/properties/INV-60.swift) and [Daily Seat](../tests/regressions/StageUniquenessTests.swift) |
| INV-92 | Committed changes drive the effects. Dispatch a stamp within 100 ms | [Effects](../flow/LandingFeel.swift) and [simulator](../app/Debug/FrameAudit.swift) |
| INV-93 | Chains change cosmetics and album entries only | [Effect purity](../tests/regressions/LandingFeelTests.swift) |
| INV-94 | Stop 9 onward has one optional change with a 144-tick lead. Existing solutions still work | [Surprise coverage](../tests/regressions/StoryTests.swift) |
| INV-95 | Next and Map each take one action. Entry unlocks within 3 s | [Journey controls](../app/RideController.swift) |
| INV-96 | Album awards are permanent, earned and traceable to a route | [Human-speed routes](../tests/properties/INV-96.swift) |
| INV-97 | Each of three arcs per venue is unlocked by seating, with ≥90% novice coverage | [Story outcomes](../tests/regressions/StoryTests.swift) |
| INV-98 | Skipping a crossing preserves story stamps | [Skip checks](../tests/regressions/StoryTests.swift) |
| INV-99 | The same app ID reads prior saves and replays and preserves earned stickers | [Paused saves](../tests/regressions/PausedV5Tests.swift) and [album](../tests/regressions/StageUniquenessTests.swift) |

## OST v2

The [score verification register](Verification-OST-v2.md#invariants) defines INV-100 through INV-119, reports both panels and identifies the measuring tools. Run `make ost-check` for the book and audition set. Run `make ost-current` for the unmodified installed files. An audition result cannot authorize an installation.

## Soundtrack integration

[INV-120 through INV-132](Verification-OST-v2-integration.md#2-invariants) cover provenance, approval, format, loudness, key, clock, joins, quotes, mix and rollback. Run `make ost-integrate-check` for both the installed and candidate panels. The book’s separate trial frown stays outside this integration.

## Build 7 · Day-one unlock

Run `make unlock-check` with Xcode and an iOS simulator. The table maps requirements to checks. Use [the verification report](Verification-day-one-unlock.md) for observed outcomes and the [device sheet](evidence/day-one-unlock/device-pass.csv) for Simon’s sandbox results.

| ID | Required behavior | Evidence to inspect |
| --- | --- | --- |
| INV-133 | A single entitlement and the entry context determine the gate independently of saved scores. | [EntitlementTests.testINV133EveryEntryContext](../tests/properties/INV-133.swift) checks all 3,072 combinations. |
| INV-134 | No entitlement requires payment for stops 1–8. | [Entry table](../tests/properties/INV-133.swift) and the [early-gate mutation](../ci/unlock_mutate.py). |
| INV-135 | Gate free-account story entry at stops 9–48. Exempt Daily Seat, tours, non-story flow, existing rooms, owners, preview and Arcade. | [Entry table](../tests/properties/INV-133.swift) and [stop 9 transaction tests](../SeatSwarmStoreTests/PassStoreTests.swift). |
| INV-136 | Today and every earlier Daily Seat remain free. | [Archive date enumeration](../tests/properties/INV-133.swift), [calendar and route checks](../tests/regressions/StageUniquenessTests.swift) and the paid-Daily mutation. |
| INV-137 | Free accounts can open the complete album, earn Daily stickers and see all previously earned items. | [Album and Settings layout](../SeatSwarmStoreTests/EntryTests.swift), [free Daily families](../tests/properties/INV-133.swift) and [retained awards and stamps](../tests/regressions/PassProgressTests.swift). |
| INV-138 | Stop input before showing the ticket. No gate may interrupt an active room. | [INV-74](../ci/evidence.py), [entry regression](../SeatSwarmStoreTests/EntryTests.swift) and [in-room mutation](../ci/unlock_mutate.py). |
| INV-139 | Back, cancellation and failed or pending requests leave progress and the paused ride intact. | [Stop 9 checkpoint and map regression](../tests/regressions/PassProgressTests.swift) and [checkout boundary tests](../SeatSwarmStoreTests/PassStoreTests.swift). |
| INV-140 | A Build 6 save retains bus access, preferences, Daily Seat and the album. | [Frozen Build 6-format fixture](../tests/regressions/PassProgressTests.swift) and [legacy album regression](../tests/regressions/StageUniquenessTests.swift). |
| INV-141 | Only verified revocation removes ownership. Restore and transient failures cannot erase it. | [Ownership transitions](../tests/properties/INV-133.swift), [restore mutation](../ci/unlock_mutate.py), [refund and restore cases](../SeatSwarmStoreTests/PassStoreTests.swift) and device steps 5–8. |
| INV-142 | No timers, urgency text, repeated prompts or notification requests. | [UL-2/3/4](../ci/unlock_lint.py), [ticket layout](../SeatSwarmStoreTests/TicketLayoutTests.swift) and manual return-to-map check. |
| INV-143 | Purchase actions and price stay outside gameplay. All three ticket actions remain reachable. | [INV-74](../ci/evidence.py), [frame checks](../ci/frames.py), [ticket geometry](../SeatSwarmStoreTests/TicketLayoutTests.swift) and device step 9 for VoiceOver and large text. |
| INV-144 | Arcade opens all eligible stops without StoreKit symbols. | [Access matrix](../tests/properties/INV-133.swift), [UL-6](../ci/unlock_lint.py) and [Arcade binary inspection](../ci/unlock-mac.sh). |
| INV-145 | Keep Seat Swarm’s name, content, audio and OST files unchanged. | [Content scope](../ci/scope.py), [UL-5](../ci/unlock_lint.py) and [pinned parent and reviewed delta](../ci/unlock_scope.py). |

## Build 8 · Clarity

[Verification and measured outcomes](Verification-build8.md) describe coverage and open checks. A numerical target remains a target until the corresponding measurement passes.

| ID | Invariant | Check |
| --- | --- | --- |
| INV-146 | Direct reach is identical to the seat graph in every campaign room and every Daily geometry. | [Seat census and date mapping](../tests/properties/INV-146.swift) |
| INV-147 | Refactoring the evaluator cannot change the result of any preference. | [Frozen evaluator differential](../tests/properties/INV-147.swift) |
| INV-148 | Every kind of reach has an outline treatment, a phrase and spoken directions. | [Exhaustive cases](../tests/properties/INV-148.swift) |
| INV-149 | A changed hover updates reach immediately. A repeated target reuses the projection. | [Buffered preview](../tests/properties/INV-149.swift) |
| INV-150 | Ring and list never change playfield hit targets. | [Input property](../tests/properties/INV-149.swift) and [native renderer probe](../app/Render/Gameplay/NeighbourRing.swift) |
| INV-151 | List every rider once. Group by status, then by cast order. Hold order while dragging. | [List properties](../tests/properties/INV-151.swift) |
| INV-152 | At standard text size show three complete rows, or two in narrow Split View, and a scroll cue. Use 44 pt minimum targets, 11 pt minimum text and at most eight words per row. | [UIKit samples](../ci/ClarityShots.swift) and [copy checks](../ci/clarity_lint.py) |
| INV-153 | Keep the Build 7 aperture and eight-point gap. | [Frame verifier](../ci/frames.py) |
| INV-154 | Standing commits, visible punches, spoken count and the completion line agree after undo. | [Move history](../tests/properties/INV-154.swift) |
| INV-155 | A current result with the same first-happy tick receives the same lantern award at any move count. | [Award property](../tests/properties/INV-155.swift) |
| INV-156 | Each recorded route reaches the final happy state at its recorded move par. | [Solver replay](../tests/properties/INV-156.swift) |
| INV-157 | Separate fit and assessment samples. Check the proposed competent gold band and silver floor at every stop. | [Locked sample and scorecard](evidence/build8/lantern-method.md) |
| INV-158 | Test refund, owned restore and the full suite three times each on both requested simulator runtimes. | [StoreKit matrix](../ci/clarity_store.py) |
| INV-159 | Each row names its rider, state and direction. Spoken seats identify who counts as a neighbour. | [Seat description](../app/Input/SeatAccess.swift) and [live label audit](../ci/ClarityShots.swift) |

## Build 9 · Release gates

| ID | Required observation | Verification |
| --- | --- | --- |
| INV-160 | Three continuous five-minute runs per scene on SpriteKit time. Frame p95 ≤ 16.7 ms, peak ≤ 50 ms, at most one frame over 33 ms per minute. | [Concert](../ci/performance.py) and [stress](../ci/stress.py) |
| INV-161 | At least half of every interval over 33 ms overlaps a single named main-thread span. | [Attribution](../tests/regressions/ClaritySpans.py) |
| INV-162 | Zero play-time texture misses and rasterizations in 48 rooms and the concert. | [Glyph census](../tests/properties/INV-162.swift) and [native inventory](../app/Debug/Tour.swift) |
| INV-163 | Per-cue wait p99 ≤ 50 ms and maximum ≤ 150 ms. No in-play player construction. Request the landing within one frame. | [Audio policy](../tests/regressions/INV-163.swift) and [profiles](../ci/release_metrics.py) |
| INV-164 | Each selection has its own layout. A reused layout requires an observed gap of 500 ms or more and an identical phase key. | [Pair audit](../ci/stress.py) |
| INV-165 | All 20 launches in each configuration match the golden replay. Both stamps on every launch arrive within 100 ms. | [Native driver](../ci/mac-qa.sh) and [table](../ci/replays.py) |
| INV-166 | Nine independent runs with three complete 15-case suites on each blocking pair. Classify the 26.5 diagnostic independently. | [Runtime selection](../ci/release_store.py) and [XCTest results](../ci/clarity_store.py) |
| INV-167 | Gold 35–75% and silver or better ≥ 85%. Only the documented stop 9 event can explain a gold miss. At least 25% must tie at the included first tick after the change. | [Independent samples](../tools/lanterns_holdout.py) |
| INV-168 | Every threshold within one tick of a scripted change must declare the correct event. | [48 stops and 72 Daily cards](../tests/properties/INV-168.swift) |
| INV-169 | D34 and INV-56 apply. Announce reach only on relevant rows, including quiet. Retain spoken seat descriptions. | [Speech tests](../tests/regressions/QuietSpeechTests.swift) and [live labels](../ci/ClarityShots.swift) |
| INV-170 | Keep Seat Swarm 0.9.0 (9), bundle, non-consumable, price and Family Sharing settings consistent. | [Identity](../ci/release_identity.py) |

## Build 10 · Phase 1

D78 changes the **simulator** verdict for INV-160/161. The simulator preserves wall-clock diagnostics, charges the entire main-thread CPU timeline and applies INV-173. INV-68 and INV-85 on physical hardware retain their original limits.

| ID | Requirement | Verification |
| --- | --- | --- |
| INV-171 | Settle only verified Full Journey deliveries through one owner on launch, refresh, purchase and updates. | [Hosted regressions](../SeatSwarmStoreTests/PassStoreTests.swift) |
| INV-172 | The launch and refresh regressions independently detect the removal of their own delivery path. | [Mutation checks](../ci/settlement_mutations.py) |
| INV-173 | Main CPU p95 ≤ 16.7 ms and peak ≤ 33 ms across every interval of all three concerts and three stress runs. | [Metrics](../ci/release_metrics.py) |
| INV-174 | Reject app and render stalls, distinguish a host pause, reject the same wall gap on hardware. | [Clock fixtures](../tests/regressions/FrameWork.py) |
| INV-175 | Report update, actions, physics, render and remaining main work with tick and thread for every interval. | [Timeline](../ci/frame_work.py) |
| INV-176 | Cancel superseded push and PR runs only within one workflow, event and ref. | [Workflow lint](../ci/release_lint.py) |
| INV-177 | Require the captured Release gallery and the reconstructed source fingerprint to match. | [Gallery check](../ci/evidence.py) |
| INV-178 | Require 0.9.0 (10) and the unchanged bundle and payment model. | [Identity check](../ci/release_identity.py) |
| INV-179 | Match the full tick digest in Debug and Release across 1,008 seeded Rush waves, six venues and every legal seat. | [Rush proofs](../tests/properties/RushProofTests.swift) |
| INV-180 | One committed sweep earns one Ripple. Keep ordinary lanterns and rider wishes unchanged on 20 replays. | [Mastery](../tests/properties/MasteryTests.swift) |
| INV-181 | Require zero undos at or below verified par. Validate six timed Remixes with 120 bot runs. | [Remix swarm](../tests/properties/RemixTests.swift) |
| INV-182 | Preserve old dates, replay a full themed cycle and decode old albums. | [Weekly](../tests/properties/WeeklyTests.swift) |
| INV-183 | Preserve the eight-point gap, punch marks, copy and hit routing in 16 additional native mode views. | [UIKit probes](../ci/ClarityShots.swift) |
| INV-184 | Keep Daily, the archive and album free. Check mode access before and after the asynchronous proof. | [Route tests](../tests/regressions/CommuterRouteTests.swift) |
| INV-185 | Record all six typed contacts. Both muted and headless runs suppress preparation and playback. | [Recorder](../tests/properties/HapticTests.swift) |
| INV-186 | Preserve old saved stories, prewarm all three keepsakes, keep signs clear and cap copy at 12 words. | [Ledger](../tests/properties/KeepsakeTests.swift) and [geometry](../tests/regressions/KeepsakeArt.py) |
| INV-187 | Prove the three stem moods, bounded gains and duck recovery with no changes to the cue or CPU deadlines. | [Mix](../tests/regressions/AudioMood.swift) and [native captures](../ci/release_metrics.py) |
| INV-188 | Verify the 13-image gallery matches production inputs. Accept only the capture commit as parent of the release evidence. | [Release check](../ci/upgrade_gallery.py) |

## Soundtrack installation · 0.9.0 (11)

| ID | Requirement | Check |
| --- | --- | --- |
| INV-189 | All 22 AAC edits match the approved source and installed manifest. The other 49 sound payloads and 17 nonmusic manifest entries stay fixed. | [Inventory](../ci/ost_approval.py) and RL-16–19 |
| INV-190 | All music, firstBus and 36 mixes meet the original duration, −24 to −22 LUFS, ≤ −6 dBTP and zero-clipping limits. | [Levels](../ci/ost_levels.py) |
| INV-191 | All 16 loops pass both channel and edge checks. All six stings exceed 0.6 correlation with their lead. | [Seams and quotes](../ci/ost_levels.py) |
| INV-192 | Three concert, three stress and one Rush run stay within INV-163 and INV-173, with no new players, art misses, renders, stale cues or new Core Audio rate-limit diagnostics. | [Native profiles](../ci/ost_runtime.py) |
| INV-193 | Observe calm, ripple, finale, duck attack and recovery with bounded gains and zero unsafe mixes. | [Mix telemetry](../ci/ost_runtime.py) and AudioMood |
| INV-194 | Restoring all 22 v1 tracks reproduces the exact original manifest. | `make ost-revert-check` |
| INV-195 | Compare the entire distribution to the pinned Build 10 inventory. Permit only the decision, version, soundtrack, verification and gallery changes. | [Scope](../ci/ost_scope.py) |
| INV-196 | All three release workflows must succeed on the same delivery commit. | GitHub Actions on release-ready |
| INV-197 | The 13 Release images must come from the immediately preceding source commit. | [Gallery](../ci/upgrade_gallery.py) |
| INV-198 | Require 0.9.0 (11) across the app and test target with the same bundle, Full Journey product and price. | [Identity](../ci/release_identity.py) |

## Build 12 · Release fixes

| ID | Required observation | Check |
| --- | --- | --- |
| INV-199 | Every Rush wait retains the original request time, cue name, tick and preceding audio work. Apply the existing 50 ms p99, 150 ms maximum and zero stale limits. | RL-21, [N1](../tests/regressions/Build12Traces.py), [winning landing](../tests/regressions/WinningLanding.py), RG-4 |
| INV-200 | Pending approval keeps stop 9 locked. One verified unfinished purchase has one acknowledgement owner, even when sources overlap. | RL-22, [N2](../ci/settlement_mutations.py), UG-3 and RG-3 |
| INV-201 | A newly attached scene completes its first presentation before its simulation clock runs. Every measured interval remains subject to the 16.7 ms p95 and 33 ms peak CPU limits. | [Entry](../tests/regressions/StagePresentation.py), [N3](../tests/regressions/Build12Traces.py), RG-4 |
| INV-202 | Version 0.9.0 (12) changes only reviewed release paths relative to 295a69e. The original bank, installed audio, manifest, purchase settings, tuning and device records stay pinned. | [Scope](../ci/ost_scope.py), identity, INV-196 and INV-197 |

## Build 14 · Release verification

| ID | Required observation | Check |
| --- | --- | --- |
| INV-203 | Rush and every live route keep all frame samples. CPU p95 ≤ 16.7 ms, peak ≤ 33 ms and zero app stalls. Failures identify frame, tick, wall time, CPU and named spans. | N4 and RG-4 |
| INV-204 | Reuse the Concert product for A and its build cache for B and C. Require seven complete routes per preset and 21 distinct traces on the same revision with the expected player hashes. | N5 and RG-4 |
| INV-205 | The versioned gallery contains 16 distinct Release JPEGs, including Rush, Remix and postcard. | N6 and G3 |
| INV-206 | All four configurations are 0.9.0 (14). The audio, manifest, rollback bank, bundle, Full Journey product and price match bc90cbd. | Identity and scope checks |

## Build 17

| ID | Required observation | Checks |
| --- | --- | --- |
| INV-207 | The bus bed continues between menu, map, settings and bus play. The opening and ending behavior is preserved. | MenuMusic, routing audit, Drive inventory and RG-4 |
| INV-208 | For every view wish, the highlighted windows and side copy agree with the current segment and evaluator. | ViewWindowsTests, Stop 4 captures |
| INV-209 | Dog guidance appears only where a rider behind the Dog can lose a sightline. | ViewWindowsTests across 48 stops |
| INV-210 | Announce a happy stretch once, show upcoming side changes, hurry and true settlement, preserve timing. | ArrivalFeedbackTests, ArrivalFeedback and simulator tour |
| INV-211 | Cancel changes nothing. Confirm clears progress, preserves preferences and ownership, and can finish on relaunch. | JourneyResetTests, JourneyStorage, StoreKit and simulator menu |
| INV-212 | Stop 1 guidance appears within one second, follows a real drag, returns after retry or undo, and has static and spoken forms. | GuidedRideTests, SeatAccess, first-ride simulator tour |

INV-205 now checks all 27 Release images, including every prior image. INV-173 still charges every sample. Independent RG-4 reporting lists all intervals over 15 ms without changing the 33 ms maximum.
