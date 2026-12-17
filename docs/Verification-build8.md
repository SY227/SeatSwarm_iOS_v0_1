# Seat Swarm 0.8.0 · Build 8

**For Simon Yam · December 17, 2026 · Playtest candidate**
Branch [build8-clarity](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/build8-clarity) from [Build 7 at 7437b72](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/7437b72764518baef2b192d21018856e32b6679b). No merge or submission.

The [build manifest](Captures/manifest.json) records the exact capture commit and the source hash for the app, project and content. The [branch history](https://github.com/SY227/SeatSwarm_iOS_v0_1/commits/build8-clarity/) identifies the delivery commit. The ZIP includes a root SHA256SUMS plus a separate [evidence inventory](evidence/build8/SHA256SUMS).

**Decision.** Keep this branch open for testing. The proposed gold band, simulator frame budget, StoreKit matrix and hands-on Release checks remain open. The [Mac instructions](../README.md) run this build independently of the checks. Use `make run-store` to see the stop 9 gate, `make run-sim` for an unrestricted Debug playthrough and the LocalStore scheme in Xcode for interactive test purchases.

## What to try

- At the bus, leave everyone unselected. Scroll the note, tap an unhappy rider and drag to another seat. The stitches move with the hovered seat. A rider across the aisle or one row back does not count.
- Try a table at the café. The facing seat counts. At the wedding a stitched connection can also run to the row behind. For a quiet wish, dashed outlines extend to two links. No best seat is marked.
- Trade two riders, undo once and finish the room. Each standing move punches the ticket. The dotted marks show par. Numbers on the result explain the route and the gold time. The first all-happy tick sets the lantern. There is no move budget.

The changes follow [D60–D67](decisions.md). The existing 48 stops, seating geometry, route witnesses, product, saves, music and audio files remain in place. Only gold and silver tick thresholds changed in [47 stage files](evidence/build8/lantern-fit.csv). The installed frown cue plays more quietly.

## Verification register

Statuses cover the specified automated observations. SKIPPED identifies a check still requiring hardware or an unobserved outcome. Device listening, actual VoiceOver speech and real purchase behaviour remain separate. Evidence paths below start in [docs/evidence/build8](evidence/build8/).

| ID | Result | Observation and record |
| --- | --- | --- |
| INV-146 | PASS | 556 campaign seats and 420 distinct pairs. All 72 Daily cards and 1,000,001 date mappings checked. [Properties](evidence/build8/properties.log) |
| INV-147 | PASS | 480,000 shuffled arrangements across 48 stops matched the frozen Build 7 evaluator for all 16 preference kinds. [Differential test](../tests/properties/INV-147.swift) |
| INV-148 | PASS | All four direct kinds and two-hop earshot have visual and spoken forms. [Reach tests](evidence/build8/properties.log) |
| INV-149 | PASS | The buffered preview follows the current candidate in one update. [Target replay](evidence/build8/properties.log) |
| INV-150 | PASS | [Seat routing](evidence/build8/properties.log) and [live ring-on versus ring-off hits](evidence/build8/screens/after/) |
| INV-151 | PASS | 1,152 settled casts and held-finger snapshots. Riders away from their seats stay listed. [Ordering](evidence/build8/properties.log) |
| INV-152 | PASS | [Row size, text size, copy and scroll ratios](evidence/build8/viewport.log) |
| INV-153 | PASS | [Before](evidence/build8/screens/before/) and [after](evidence/build8/screens/after/) reserved margins |
| INV-154 | PASS | 1,617 commits, 560 rewinds and 415 replays in the [receipt test](evidence/build8/properties.log). [Spoken receipt](evidence/build8/screens/after/) |
| INV-155 | PASS | [1,680 time awards](evidence/build8/properties.log) with move counts varied. The legacy fallback for logs missing the first-happy tick remains. |
| INV-156 | PASS | The [solver replay](evidence/build8/properties.log) reached par in all 48 rooms with 504 drops total. |
| INV-157 | FAIL | [Stop 9](evidence/build8/lantern-holdout.csv) exceeds the proposed gold ceiling by 0.15 percentage points. |
| INV-158 | FAIL | [Per-runtime logs and invocation records](evidence/build8/storekit/) |
| INV-159 | PASS | [Live accessibility labels and selected seats](evidence/build8/screens/after/). Listening on a device is pending. |
| INV-56, INV-57 | PASS | [Count-only lint](evidence/build8/clarity-check.log) and [gameplay geometry](evidence/build8/frames/) |
| INV-68 | FAIL | [Five-minute concert and stress measurements](evidence/build8/performance/) |
| INV-84, INV-90 | PASS | [Full Swift run](evidence/build8/portable-verify.log), including [timing](../tests/properties/INV-84.swift) and [first-appearance lessons](../tests/regressions/LandingFeelTests.swift) |
| INV-85 | SKIPPED | [Step 8](evidence/build8/device-pass.csv) needs a physical iPhone trace. |
| INV-110 | PASS | [Sample peaks and RMS at playback gains](evidence/build8/audio.log) |
| INV-133–141 | PASS | [Entitlement and progress tests](evidence/build8/unlock-mutations.log), [3,072 entry contexts](evidence/build8/portable-verify.log) and [hosted cases](evidence/build8/storekit/). The sandbox pass remains separate. |
| INV-142–143 | PASS | [Ticket layout, controls and accessibility](evidence/build8/storekit/) |
| INV-144 | PASS | [Arcade and storefront link checks](evidence/build8/builds.log) |
| INV-145 | PASS | [Parent hashes and soundtrack checks](evidence/build8/audio-preservation.log) and [permitted deltas](evidence/build8/approved.json) |
| CL-1–7 | PASS | [Boundaries, numerals, exhaustive switches, no solver advice, copy, freeze and ethics](evidence/build8/clarity-check.log) |

## Why the note won

[A](evidence/build8/swarm/A-preflight.log) keeps every rider available without a selection. It shows reach on tap and drag and marks moves without a second live number. [B](evidence/build8/swarm/B-preflight.log) put a live move count next to the happy count. It failed CL-2 and INV-56. [C](evidence/build8/swarm/C-preflight.log) removed the list, the selected-seat ring and standing punches. It failed the overview and tap requirements. The [retirement record](evidence/build8/swarm/removal.log) includes both local trial commit IDs. Their [B patch](evidence/build8/swarm/B.patch) and [C patch](evidence/build8/swarm/C.patch) reproduce the rejected code from the documented parent. Those trials stopped at preflight. There are no comparative timing, device, word-count or speech scores for B and C.

The original count of 356 geometric pairs excluded 64 table-only links. Adding 79 facing pairs and deduplicating the 15 that also meet the bench rule gives 420. [The census](evidence/build8/properties.log) assigns 309 to benches, 79 to facing and 32 to wedding rows. A front sightline by itself has no effect on this calculation.

## Play area and screenshots

The comparison uses the same four UIKit child viewports inside an iPad simulator for both revisions. Each viewport has the declared safe insets. These are instrumented views, including a narrow Split View size. The [separate simulator tour](evidence/build8/replay.log) checks real phone geometry. No physical-device result is inferred.

| View | Play width / safe width | Before and after | Visible rows | Minimum list font |
| --- | --- | --- | --- | --- |
| iPhone | 458 / 750 pt | 61.07% | 3 plus half | 12 pt |
| SE | 441 / 667 pt | 66.12% | 3 plus half | 11 pt |
| iPad | 909 / 1376 pt | 66.06% | 3 plus half | 12 pt |
| narrow | 303 / 458 pt | 66.16% | 2 plus half | 12 pt |

[All 16 combinations](evidence/build8/viewport.log) cover stops 1, 9, 25 and 41 with at least 44 pt per row and 8 pt between the play area and controls. Tap selection, the move receipt, neighbour names, hit targets and individual accessible rows were checked. Each before image has a matching list view and a selected-rider view. In the first run a test looked for the literal word “neighbour” and missed valid labels like “same bench”. The verifier now checks the actual direction for each stop as well as exact row labels and seat descriptions. The simulator reported a landscape window while the [raw images](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50112636899) already showed the game upright. Rotating those images cropped out controls. The gallery uses the complete game rectangle from each original, with only the surrounding black padding removed. [Crop coordinates and checksums](evidence/build8/viewport-crops.log) list the original hash followed by the delivered hash. The [previous failure](evidence/build8/crop-before.log) now has a [passing regression](evidence/build8/crop-after.log) across all 48 recorded originals. The revised macOS capture script still needs a live rerun.

## Frame timing and sound

The brief reports a Build 7 concert peak of 942.158 ms and stress peak of 260.564 ms. Neither original interval has a synchronized trace here. It would be speculative to assign either historical maximum to one function.

**Reproduced delays.** The [first five-minute concert](evidence/build8/performance/first/performance/results.log) recorded 65 intervals above 33 ms. The longest, 416.762 ms, overlapped 59.151 ms of main-thread audio work. In all, 34 long intervals overlapped a recorded span longer than 10 ms. The [first regression test](evidence/build8/performance/first/spans.log) counted 26 slow audio calls and two slow list refreshes. The longest ring update was 0.004 ms. The [first stress run](evidence/build8/performance/first/stress/results.log) peaked at 285.595 ms. Even its worst measured sign placement cost only 368.042 µs. Neither run accounts for every gap.

**What changed.** Player construction, playback, delegate callbacks and fades now share an ordered audio thread. The main thread posts immutable snapshots. List rows reuse measurements, fonts and images, with layout only when needed. The hint search runs against a snapshot with a validity check. At tick 960 the [portable probe](evidence/build8/properties.log) measured 499.867 µs synchronously and 3.449 µs to defer the search. Those timings describe one code path. They cannot establish the cause of the old maximum.

**After the changes.** On [35853eaf](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50110675516), the [concert profile](evidence/build8/performance/performance/results.log) recorded 17,681 intervals. The 95th percentile was 18.265 ms, the maximum was 398.462 ms and 54 exceeded 33 ms. The longest main-thread audio call fell from 65.596 to 3.061 ms. The longest ring call was 0.007 ms. The audio queue still waited up to 2,164.118 ms. That is a possible source of late sound. The [span check](evidence/build8/performance/spans.log) failed on the first list layout at 68.215 ms. It finished about 0.920 seconds before the first frame in the [recording](evidence/build8/performance/performance/Performance.json), according to the [uptime log](evidence/build8/performance/performance/ClarityTiming.json). During the timed interval the longest list call was 14.620 ms. Just one of the 54 long intervals overlapped a recorded main-thread span over 10 ms. The longest interval had no such overlap. The remaining cause is unresolved.

The [stress replay](evidence/build8/performance/stress/results.log) peaked at 317.144 ms, with 70 intervals above 33 ms. The validator also flagged 603 layouts for 604 selections. Worst sign placement was 247.625 µs. The [separate input probes](evidence/build8/replay.log) peaked at 625.46 µs on iPhone, 307.33 µs on SE and 581.08 µs on iPad. The phone and iPad exceed the proposed 500 µs target. Leave INV-68 failed until both profiles pass and capture the main thread and compositor together on hardware for INV-85.

[Audio before](evidence/build8/audio-before.log) and [after](evidence/build8/audio.log) use the same samples. At a gain of 0.12 the frown measures −27.741 dBFS peak and −34.143 dBFS RMS. Even the quieter chain3 mix reaches −21.688 peak and −33.699 RMS. These are sample-domain measurements with the applied gains. The original asset-level audit still records the historical unscaled levels. A listener should compare the two on the phone.

## Purchase checks

The [hosted XCTest](../SeatSwarmStoreTests/PassStoreTests.swift) writes a separate byte-matched temporary catalog for each case. It checks that the local store can disable dialogs before a transaction, verifies settlement, and tears down the test directory. The [serial runner](../ci/clarity_store.py) requires the exact iOS runtime. A separate cold-start cancellation probe does not count toward the nine required invocations. Each round below runs refund alone, owned restore alone and the full suite. A full run needs all 15 cases. Each row below uses the recorded job in its linked log. The hash lists inside c5-raw and c6-raw cover the original, unabridged logs. The folders contain selected lines for replay. The Build 8 evidence index covers those excerpts.

| Revision | Runtime | Cold check | Refund | Owned restore | Full | Total | Record |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 26703052 | iOS 26.2 | — | 2/3 | 3/3 | 3/3 | 8/9 | [CSV](evidence/build8/storekit/c2-26.2.csv) · [log](evidence/build8/storekit/c2-26.2.log) |
| 26703052 | iOS 26.5 | FAIL | 0/3 | 0/3 | 0/3 | 0/9 | [CSV](evidence/build8/storekit/c2-26.5.csv) · [log](evidence/build8/storekit/c2-26.5.log) |
| 81336e15 | iOS 26.2 | — | 3/3 | 3/3 | 3/3 | 9/9 | [CSV](evidence/build8/storekit/c3-26.2.csv) · [log](evidence/build8/storekit/c3-26.2.log) |
| 81336e15 | iOS 26.5 | FAIL | 0/3 | 0/3 | 0/3 | 0/9 | [CSV](evidence/build8/storekit/c3-26.5.csv) · [log](evidence/build8/storekit/c3-26.5.log) |
| bbf40ec6 | iOS 26.2 | — | 3/3 | 3/3 | 3/3 | 9/9 | [CSV](evidence/build8/storekit/c4-26.2.csv) · [log](evidence/build8/storekit/c4-26.2.log) |
| bbf40ec6 | iOS 26.5 | FAIL | 0/3 | 0/3 | 0/3 | 0/9 | [CSV](evidence/build8/storekit/c4-26.5.csv) · [log](evidence/build8/storekit/c4-26.5.log) |
| 35853eaf | iOS 26.2 | PASS | 3/3 | 3/3 | 3/3 | 9/9 | [CSV](evidence/build8/storekit/c5-26.2.csv) · [log](evidence/build8/storekit/c5-26.2.log) · [parser replay](evidence/build8/storekit/c5-parsed.log) |
| 35853eaf | iOS 26.5 | FAIL | 0/3 | 0/3 | 0/3 | 0/9 | [CSV](evidence/build8/storekit/c5-26.5.csv) · [log](evidence/build8/storekit/c5-26.5.log) |
| 9068dfc2 | iOS 26.2 | PASS | 3/3 | 3/3 | 3/3 | 9/9 | [CSV](evidence/build8/storekit/c6-26.2.csv) · [log](evidence/build8/storekit/c6-26.2.log) · [parser replay](evidence/build8/storekit/c6-parsed.log) |
| 9068dfc2 | iOS 26.5 | FAIL | 0/3 | 0/3 | 0/3 | 0/9 | [CSV](evidence/build8/storekit/c6-26.5.csv) · [log](evidence/build8/storekit/c6-26.5.log) |

**iOS 26.2.** The first isolated refund timed out waiting for the initial request. All three full suites and the next two isolated refunds passed. The harness subsequently added a cold-start probe on this runtime as well. The earlier timeout remains in the table. On 81336e15, two isolated refunds emitted finish warnings while the settlement checks reported no unfinished transactions. The [9068dfc run](evidence/build8/storekit/c6-26.2.csv) logged four such warnings in round one. The [independent check](evidence/build8/storekit/c6-parsed.log) still confirmed all the required cases, exits and settlement observations. These warnings remain a reason to verify the sandbox on a phone.

**Parser correction.** On 35853eaf and 9068dfc, all nine Xcode invocations returned zero with all cases passing and no settlement issues. The first script incorrectly expected the same final text for both builds and prebuilt tests. Prebuilt runs say `TEST EXECUTE SUCCEEDED`. The [original script result](evidence/build8/storekit/parser-before.log) and raw matrix rows retain that false failure. Rows with a parser replay link show the [corrected reading](evidence/build8/storekit/parser-after.log) of the recorded output. The [regression test](../ci/test_clarity_store.py) requires zero exit status, exact runtime, verified catalogs, expected cases and settlements. It rejects deliberately damaged reports. [All six ticket views](evidence/build8/storekit/tickets.log) expose three reachable controls each.

**iOS 26.5.** Xcode 26.6 on the 26.5 simulator verified the writable copy, then reported SKInternalErrorDomain Code 3 on configuration changes. On [9068dfc](evidence/build8/storekit/c6-26.5.log), the cold check and all nine required invocations failed. The four UI cases still ran in each full suite. That rules out a read-only source catalog as the sole explanation. An exact-runtime fix is unverified. The test stops before purchase when the local storefront cannot be enabled. No paid access rule or live product was changed.

## Lanterns and Daily Seat

The [fit](evidence/build8/lantern-fit.csv) used seeds 227–426. The [initial evaluation](evidence/build8/lantern-holdout-initial.csv) used 1,227–1,426. After stop 9 missed, a fixed expansion across **every** stop retained all initial records and unchanged thresholds. The [expanded panel](evidence/build8/lantern-holdout.csv) covers 1,227–3,226, or 96,000 pairs. The [method and raw hashes](evidence/build8/lantern-method.md) document that sequence. A [fresh run](evidence/build8/holdout-integrity.log) checked the same observations.

- Competent gold ranged from 42.00% to 75.15%. Silver or better ranged from 92.40% to 97.80%. All 48 meet the proposed silver floor. Only stop 9 misses the proposed 35–75% gold range.
- At **The Window Table**, 352 of 2,000 runs finish by tick 1,200. Another 1,151 finish on tick 1,201. The attainable rates jump from 17.60% to 75.15%. An integer threshold alone cannot put this room in the band. I kept the time rule and the original gold cutoff. The strict check still fails.
- The profile named novice gets gold on 99.05–100% of runs. [The persona](../swarm/Personas/LanternPersona.swift) makes decisions in 90–180 ticks with 15% error, compared with 300–480 ticks and 20% for competent. The fit also protects that faster profile’s 98th percentile. These simulations cannot predict a human beginner’s score.
- [365 Daily seeds](evidence/build8/daily-year.csv) give 46 bus, 77 café, 60 concert, 121 ferry, 45 theater and 16 wedding. The authored deck assigns 24 of 72 cards to ferry and three to wedding. The observed mix follows that deck, so I left the weights alone.

## Provenance and repeatability

The [223-file Build 7 inventory](evidence/build8/build7-evidence.sha256) predates the feature changes. A clean parent checkout supplied [portable checks](evidence/build8/baseline.log), [native replays](evidence/build8/baseline-ios.log), [unlock tests](evidence/build8/baseline-unlock.log) and [audio verification](evidence/build8/baseline-integration.log). The [initial failure](evidence/build8/preflight.log) records all 14 unimplemented checks.

The [first testable Build 8](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/81336e15f95fa4ed714077e0df51b6d907897552) supplied the first detailed profile. The [audio and layout revision](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/35853eaf8ae80f74642dd66d84eddfc3b590dbe7) moved playback to its own thread. [9068dfc](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/9068dfc26b74d4c282da1f61103ec682aaff339c) changed the capture tooling and excluded a Python check from Swift package discovery.

On that fresh [Linux checkout](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50112636904/job/154513388443), [make verify](evidence/build8/portable-verify.log) passed 177 tests. The [separate strict run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50112636899/job/154513387629) failed solely on the [held-out scoring target](evidence/build8/clarity-check.log). [Four deliberate regressions](evidence/build8/unlock-mutations.log) were rejected. [The Debug and Release replays](evidence/build8/replay.log) and [Release images](Captures/README.md) are from the matching production sources. The earlier gallery failed the source check after the audio revision. The replacement matches the production hash. The delivery adds the gallery, report, test evidence, parser and capture checks. The fresh-checkout logs identify the earlier tested revisions. This package makes no further changes to the app, content or project.

The historical soundtrack tools expect a frozen older app. [The scope check](../ci/unlock_scope.py) verifies the installed files and reviewed changes, then reconstructs the older inputs for those legacy checks. The new [playback check](../ci/clarity_audio.py) measures live gain settings separately.

From the project root, verify files before editing the worksheets. To reproduce the strict test, run the last command with the pinned Swift toolchain. Native checks need Xcode with the appropriate runtimes. Linux reports those steps as skipped.

```sh
shasum -a 256 --quiet -c SHA256SUMS
python3 -B ci/clarity_check.py --evidence
python3 -B ci/frames.py --clarity docs/evidence/build8/screens/after
python3 -B tools/lanterns_holdout.py --check-evidence
make clarity-check
```

## Decisions left with Simon

1. Decide whether to accept the stop 9 exception or revisit the proposed band. No tolerance was added to the gate.
2. Try the [ten Release checks](evidence/build8/device-pass.csv) including the concert trace, plus the [nine D59 sandbox steps](evidence/build8/purchase-pass.csv) on a dedicated installation. The worksheets start blank. Never enter account credentials or receipts.
3. Confirm that the three-row overview, two rows when narrow, standing punches, dotted par, completion numbers, undo and wedding links answer the original questions. If the par marks add pressure, the time award can stay unchanged while their presentation is reconsidered.
