# Seat Swarm · Build 10 verification

**iOS 0.9.0 (10).** Hardware sign-off remains with Simon. Simon controls the merge, the release decision and App Store Connect. A version number alone conveys no approval.

[Release branch](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/release-ready) · [Starting revision](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/758f624250ea7982611acc2462cd3112189d06c8) · [Failing preflight](evidence/build10/preflight.log) · [Evidence index](evidence/build10/README.md)

## Starting blockers

| Check | Evidence on Build 9 | Work in this phase |
| --- | --- | --- |
| StoreKit | [iOS 27.2](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50175412960/job/154734122604) finished 6/9. Two failed full suites left a transaction after the restore-failure case and one after the ticket tap. | One verified settlement owner, an unfinished scan, entitlement settlement, two recovery tests and two deletion mutations. Retain all 15 existing tests and add two. |
| Simulator | Earlier long wall intervals lacked measured render work. The 758f624 series was queued at preflight. | Capture CPU plus wall time for every frame. Charge nested work once. The hardware rule still rejects a long wall interval. |
| Captures | G1 and UG-1 rejected the older ebeac54 manifest. | Rebuild the gallery using G3. Keep the full source fingerprint and the hash of each JPEG. |
| Queue | All five workflows lacked cancellation. | Cancel a superseded push or PR on its own ref. Keep manual and scheduled work independent. |

## Reproduction

Verify the archive with `shasum -a 256 -c SHA256SUMS` inside the extracted project. Use `make upgrade-check` with the pinned Swift version. It runs `make release-check` once and then compares the seeded mode suites. macOS adds the hosted suites, two mutation tests, native UI checks, 20 Debug and Release replay pairs and three captures in each scene. Each blocking runtime must pass nine isolated runs plus cold cancellation. iOS 26.5 receives no purchase credit for a known setup failure. Each five-minute profile must meet the same audio, artwork and layout rules.

[Settlement study](evidence/build10/swarm/passstore/README.md) · [Decision log](decisions.md) · [Invariant register](invariants.md)

## Progression rule

All 29 required jobs passed together on [7049424](evidence/build10/7049424/checks.json) before work began on the upgrade. The six profiles recorded a worst app p95 of 2.165 ms and a 20.233 ms peak. Both blocking StoreKit pairs passed nine runs and a separate cold probe, with 17 cases in each full suite. Xcode 26.5 reported only the known pre-purchase setup exception. No solver wave count, feel result or editorial rating is inferred from portable tests. Use the evidence index for the latest measured state.

## Manual handoff

Leave the [device worksheet](evidence/build10/device-pass.csv) and [sandbox worksheet](evidence/build10/purchase-pass.csv) blank until the corresponding flows are available and tested on hardware. The worksheets cover the complete requested scope, including gated features. Keep credentials out of both sheets. Confirm [App Store Connect](AppStoreConnect-day-one-unlock.md) and sign both sheets before release.

## Phase 1 follow-up

The [first gallery run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50196233226) cleared the capture mismatch. Both recovery mutations failed at the intended assertion on Xcode 26.2. All 20 Debug and 20 Release replays matched. The maximum landing dispatch took 1.40 ms in Debug and 0.69 ms in Release.

[Concert run 2](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50196233226/job/154808330216) blocked the release. Frame 15,906 used 33.761 ms of app CPU, including 21.368 ms in the rider list. Separately, cue 54 waited 381.875 ms and missed its 150 ms deadline. A [replay](../tests/regressions/ConcertBudget.py) checks that the [original samples](evidence/build10/a44f459/concert-2.json) still fail both checks. Every updated run must include six new profiles with no drops.

The fix keeps both status presentations ready on each rider button and measures row binding and VoiceOver ordering independently. A single audio thread now wakes explicitly when a burst arrives, accepts commands before startup completes, and checks the player's position near a score loop. The trace identifies a long wait before execution. It cannot distinguish an audio-thread wake delay from a blocked player query. Fresh traces include separate room, score clock and stem mix measurements. The deadline still starts at the original request.

The [26.2 matrix](evidence/build10/a44f459/store-26.2.csv) passed the cold probe and 9/9 tests with 17/17 cases on each full run. The [26.5 diagnostic](evidence/build10/a44f459/store-26.5.csv) reproduced FB22237318 in all ten runs before purchases. It supplies no purchase credit.

### Shared storefront lifecycle

[The 27.2 suite](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50196233226/job/154808330356) passed the cold probe and [6/9 runs](evidence/build10/a44f459/store-27.2.csv). All three full suites passed both interrupted purchase tests, but four settlement observations failed elsewhere. A pending request in the second suite granted access before the test approved it. The old log cannot identify that receipt. The app could overlap a startup scan with checkout, and the test could clear the shared catalog before all consumers exited.

Checkout now waits for the initial scan. Each owner inspects the verified queue for its matching receipt before its single acknowledgement. The hosted fixture waits for operations and listeners to stop before clearing history, then checks the test catalog, entitlements, transaction history and unfinished queue before starting another case. A late delivery at teardown fails the live gate. The original settlement checks and their fixed timeout remain intact. Any remaining mismatch requires investigation rather than a repeated run.

### Finish and restart in one frame

[Concert 1 on 8b913ae](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50209572031/job/154850458871) measured one 38.909 ms frame. [The captured interval](evidence/build10/8b913ae/reset.json) starts at tick 14,399 and ends at tick 0. It included both the last presentation and a second presentation during the immediate restart. On a running, fully prepared scene, a same-stage restart now resets the room and sound immediately. The next zero-delta scene update presents tick 0. A tool visibility change also waits for the matching note text before laying out the controls. The simulator still measures the full interval and the same restart. [The regression](../tests/regressions/RestartPresentation.py) checks that the historical sample still fails.

### Checkout evidence and audio handoff

On 8b913ae, [iOS 27.2](evidence/build10/8b913ae/store-27.2.csv) passed the cold probe and all nine runs including three 17/17 suites. Every full run logged all 13 settlements and no finish errors. [Both deliberate mutations](evidence/build10/8b913ae/mutant-verdict.json) produced their intended failures. [Forty replays](evidence/build10/8b913ae/replays.tsv) matched.

[Concert 3](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50209572031/job/154850459023) found a separate [36.347 ms frame](evidence/build10/8b913ae/handoff.json) with 33.222 ms of audio dispatch on a room snapshot tick. Cue delivery met its deadline. The prior trace does not separate the cost of queueing from run-loop contention. The audio owner now receives one asynchronous wake per burst, so installing the run-loop block and waking it never run inside the producer. The queue still delivers discrete events in order and replaces only mix snapshots. No deadlines, timestamps or CPU limits have changed.

### Deferred work after rider selection

[Stress 3 on 3d2f3fd](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50220844254/job/154887731938) completed 605 selection and layout pairs. The [next frame after selection 170](evidence/build10/3d2f3fd/selection.json) used 41.300 ms, including 41.087 ms on the main thread between callbacks. All 100 samples with more than 15 ms between callbacks across the three stress runs fell on the selection or its following frame. This timing implicates deferred presentation, but the original trace cannot identify an individual UIKit operation.

The note now keeps a bounded detail sheet for each rider, with separate content and layout checks for text, Dynamic Type, tools and dimensions. It prepares paper at entry and measures subsequent draws and fallbacks. The completion ticket reuses the paper separately from live pips and punches. Both the count and accessibility description still follow the committed state. The new [selection](../tests/regressions/RiderDetails.py), [paper](../tests/regressions/NotePaper.py) and [ticket](../tests/regressions/TicketRedraw.py) controls preserve the failed measurement and verify cache invalidation. The stress workload, input pairing and full CPU intervals are unchanged.

## Optional modes and the album

[Phase 2 source](evidence/build10/phase2/README.md) passed the portable properties, both simulator builds, replay checks and the extended layout audit. The [release matrix](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50252161969) then exposed a hosted regression. [EntryTests on 913a71c](evidence/build10/913a71c/album.log) found seven sections in the free sticker album. Three viewport assertions failed. The 13 purchase cases in that hosted suite passed. An album layout failure still blocks the entire hosted run.

The fix keeps the original five sections and both Daily sections. Weekly stamps and Rush records join the existing Journey stickers list. The typed projection leaves the old awards and file format intact. It shows only the highest wave per venue. The [regression](../tests/regressions/AlbumSections.py) rejects the old layout and missing rows. The original Apple tests and their budgets are unchanged. The corrected build must pass the hosted suite, both required runtimes and the diagnostic in the final full run.

The [source log](evidence/build10/phase2/source.log) records 1,008 seeded waves. The same arrays of legal moves and per-tick hash sequence must reproduce under Debug and Release. The [pacing comparison](evidence/build10/swarm/pacing/README.md) records all 680 replay comparisons. Rush and Remix are independent of the paused campaign room and never write campaign lanterns. Stop 9 retains the exact scripted exception of 75.15% Gold and 96.35% Silver or better in the held-out sample. All campaign files remain pinned.

## Final source and verification

The [motion comparison](evidence/build10/swarm/feel/README.md) compiles all three curves against the shipped simulation. A and C share identical input, hash and commit timing. A adds three lift poses and six haptic event types. The [recorded observations](evidence/build10/swarm/feel/study.log) distinguish the clearance between a rider and an adjacent ring from the eight-point gap between the play aperture and the controls. An envelope intersection indicates a risk in the model, not a measured device defect.

The simulator layout audit loads a v1 ledger into a temporary test process, checks three mounted keepsakes and captures the transition and both endings. It checks all three music moods after the last room sample. The six live profiles must retain their own timing data and show duck activation, restoration and bounded mix levels. Only the existing installed soundtrack is eligible. Neither the recorder nor the simulator can verify the physical sensation of a contact.

[Final source evidence](evidence/build10/phase3/README.md) and the [Release manifest](Captures/manifest.json) identify the captured revision. The separate QA archive supplies the evidence collected after this project was committed. The final check ties the evidence commit to its direct source parent. A failing job or a missing artifact keeps automated approval open. Both blank worksheets remain necessary for release.

### First-display correction

[Phase 2 stress 3](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50252161969/job/154989903698) recorded 72.600 ms of main-thread CPU on the second callback, with 72.281 ms between callbacks. The note paper draw accounted for only 0.213 ms. The preceding Concert scene had received just two updates when the crowd replaced it. In the [other available traces](evidence/build10/913a71c/entry-comparison.csv) it had received 149 or more. This timing identifies a cold handoff without attributing the whole interval to one drawing operation.

Each rider sheet now prepares text and wish-mark backing layers during entry. For a scene replacement the stress driver waits for the same rendered Concert readiness as the tour and commits the previous view’s pending layout before attaching the 200-rider scene. This work stays in the stage-entry span. The Concert performance path still starts after its original texture and audio barriers. All stress callbacks remain measured, including tick zero, both warm-up seconds, the first selection, 48 signs and all voice bursts. [The regression](../tests/regressions/FirstDisplay.py) verifies that the [failed trace](evidence/build10/913a71c/first-display.json) remains over budget and checks six mutations.

The [album recheck on e616526](evidence/build10/913a71c/album-recheck.log) passed all 17 original and recovery cases on iOS 26.2. The [same source’s portable suite](evidence/build10/913a71c/mode-recheck.log) passed 215 tests. Neither run substitutes for the final release matrix.

### Concert scenery correction

[Phase 2 Concert 2](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50252161969/job/154989903818) exceeded 33 ms on the updates starting at ticks 1,679, 5,039 and 13,439. The [three intervals](evidence/build10/913a71c/concert.json) include 17–25 ms between callbacks. At the 38.274 ms peak, updating rider wishes cost 11.54 ms and laying out the note cost 7.47 ms. The [regression](../tests/regressions/ConcertRows.py) regrades all three as stalls.

Each rider keeps one button. At entry the note lays out alternate seated wishes using the same words and symbols as the live projection. Equal-height rows change position without rebuilding the paper. A changed viewport, a taller wish or an unprepared state still takes the full layout path. The [projection test](../tests/regressions/ConcertSwitchTests.swift) compares all 48 openings and every Concert 48 scenery change with the prepared rows. Speech follows the live row and the scroll view follows the committed order. The ticket reuses its committed counts and redraws its move strip when the receipt changes. The app and host budgets remain unchanged.

The same five-section assertion also failed in all three full suites on [26.2](evidence/build10/913a71c/store-26.2.csv), [27.2](evidence/build10/913a71c/store-27.2.csv) and the [26.5 diagnostic](evidence/build10/913a71c/store-26.5.csv) on 913a71c. The two blocking runtimes recorded 13/13 settlements per suite. The diagnostic rejected the unrelated layout error even in the presence of FB22237318. A pre-purchase setup exception can never qualify a blocking runtime.

### Stress scene handoff

The [targeted stress run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50257815901/job/155008704034) on a24446c still recorded [35.336 ms](evidence/build10/a24446c/handoff.json) on the second update. It attributed 34.99 ms to the interval between callbacks, including 1.86 ms drawing the paper. The timing cannot divide the remaining cost among SpriteKit, UIKit and other main-thread work.

The stress driver now detaches the outgoing Concert graph in its own transaction and binds existing textures to each of the 48 incoming signs before presenting the scene. It keeps the same view, audio, score and assets. [The regression](../tests/regressions/SceneHandoff.py) rejects the original trace and checks that frame zero still measures the first selection, full voice burst, uncached placement, 200 moving riders and all sign updates. No extra render, warm-up interval or excluded sample was added.

### End-of-ride controls

[Concert 1 on db0fef7](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50270654563/job/155051883380) exposed a separate [62.936 ms frame](evidence/build10/db0fef7/controls.json). At 14,399 → 14,400 the rider list took 0.033 ms. The note layout took 38.710 ms, of which reconfiguring Hint occupied 23.557 ms when Undo disappeared. Restart occurred 19 callbacks later. That sample blocks the [earlier candidate](evidence/build10/db0fef7/README.md).

The note now keeps separate single and paired native buttons, prepared at entry. When a nonempty footer replaces another of the same height, only the active controls and their speech order change. The rider list keeps its dimensions and scroll offset. The compact tutorial, empty control bar, rider detail, viewport and font changes still use normal layout. The [trace test](../tests/regressions/EndControls.py) rejects the measured stall. The simulator also exercises six transitions per viewport and checks hit routing, hidden controls, reuse of Hint and VoiceOver order. All full-run timers and limits are unchanged.

### Returning from a rider note

[Concert 2 on db0fef7](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50270654563/job/155051883149) recorded [three consecutive intervals](evidence/build10/db0fef7/list-return.json) covering a selection, the return to the list and a delayed 33.924 ms frame. Of the 32.413 ms between callbacks, 1.753 ms went to copying the prepared paper into a UIKit drawing context. Other pending display work shares the interval. The trace does not identify every contributor.

The note now binds the matching background image directly to its Core Animation layer. If either size or scale differs, UIKit draws the background as before. No live controls or text are flattened. Selecting a rider publishes the rule note once during the immediate redraw. [The regression](../tests/regressions/PaperReturn.py) regrades the three original intervals, including the delayed frame. The same selection, signs, audio, launch and restart remain in the five-minute profile.

### First ticket count after a music change

[The controls preflight](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50280957339/job/155086864266) reduced the end-of-ride interval to 3.779 ms. It also recorded a [37.174 ms interval](evidence/build10/1077aed/ticket.json) at tick 3,359. The ticket update used 16.168 ms and the ink draw used a further 2.404 ms. Previously, the first appearance of a new count could still create and typeset its label during a scenery change.

The entry pass now prepares zero through the current seated total after the ticket is laid out. Forecasts remain separate. A changed cast can still rebind the same labels. The live ticket and its spoken value remain authoritative. [The source regression](../tests/regressions/TicketEntry.py) rejects the historical frame. UIKit checks the real label inventory and the single visible count on all 16 campaign views.

### Switching settled rider wishes

[The next preflight](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50284980750/job/155100500349) measured a [47.461 ms Concert frame](evidence/build10/9f33cb4/binding.json) at 5,039 → 5,040. The ticket took 0.407 ms, while switching the rider rows took 38.517 ms. This failed both the app budget and the separate list limit.

The same native rider button now switches its prepared, passive layers together without an implicit animation. Unchanged riders avoid a second binding. The button reads its spoken value from the current committed row on every request. VoiceOver also receives the changed label when active. Tall or newly introduced rows retain the normal measurement path. The [trace regression](../tests/regressions/LayerSwitch.py) retains the failure. The native tests advance a copy of Concert 41 through the first change and return at all four widths. They compare live labels, the selected drawing layer, button order and scroll position against the settled projection.
