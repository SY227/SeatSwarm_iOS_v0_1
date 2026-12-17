# Seat Swarm 0.9.0 (9) · Release verification

**Decision for Simon Yam — hold submission.** Build 9 is a testing build. Merge and submission remain with Simon. Require all five automated gates on the same revision and both signed hardware worksheets. The branch name does not confer approval.

[Release branch](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/release-ready) · [Build 8 baseline](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/faec1027a76bdae427eb87f06ae76ee13f6efc4f) · [Release gate run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50149485236) · [Native builds and captures](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50149485136) · [Unlock and audio](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50149485118)

The [clean Linux checkout](evidence/release/release-check.log) records the full SHA of the measured implementation, 4287ece. The [measurement index](evidence/release/index.md) separates observations by source revision. The delivery adds verification records and test harness fixes. Use the branch head for final same-revision checks. A Linux success alone cannot satisfy native checks. Older measurements are identified by their source commit.

## QA results

A first concert trace showed a 1,933.328 ms frame at 3.117 s, with 1,918.81 ms in detail layout. The follow-up now measures each rider’s native detail sheet at entry and restores the list. It brackets actual SpriteKit action and simulation work in both scenes. Idle time between updates still receives no credit. The [profile table](evidence/release/A-timings.md) and [individual cue delays](evidence/release/audio/) describe the original measurements. New profiles are required to establish the effect of the fix.

The first stress series showed repeated bursts in which the first request arrived promptly and later requests waited behind activation of a recycled voice. The follow-up prepares idle players on completion, pauses preempted players and records start and recycle work separately. The original per-cue deadline and measurement remain intact. The [long frame analysis](evidence/release/A-diagnostics.md) keeps unaccounted time visible.

The next measurements isolated another first-use cost around the first completed move. One follow-up trace spent 4,530 ms in note layout at tick 219, when Undo becomes available. The controller now prepares solo and paired button configurations at entry and measures control configuration separately. Subsequent runs must establish how much of this delay was associated with the controls.

The [red preflight](evidence/release/preflight.log) records the initial failing assertions. The first integration identified two synthetic stage schedules on the tutorial silver cutoff and a Swift name collision. The corrected tests move only their synthetic time origins and preserve the same preview distances. The production schedule and thresholds are unchanged.

| Run | Result and evidence |
| --- | --- |
| [Portable verification](evidence/release/verify.log) | 186 tests, zero failures. Swift 6.0.3 verified formatting, project generation, both golden replays, stage routes, campaign and smoke simulation. |
| [Deep suite](evidence/release/deep.log) | 186 tests, zero failures. All 480,000 shuffled seatings agree with the previous evaluator. |
| [Mutations](evidence/release/mutations.md) | 115 of 115 injected faults detected. The [unlock tests](evidence/release/swift.log) also rejected four purchase-policy faults. |
| [Campaign](evidence/release/campaign-swarm.md) | 24,000 sessions across 48 stops, five personas and both guard settings. All passed. [Every-seat tests](evidence/release/all-drops.log) passed. |
| [Bus simulation](evidence/release/bus-swarm.md) | 5,000 sessions per guard configuration. Zero unhappy positions with no possible improvement before the next environment change. |
| [Audio and offline checks](evidence/release/portable.log) | Frown gain, installed recordings, project shape, content, lints and simulated negative controls checked. Release links StoreKit. The Arcade binary contains no StoreKit import. |
| [iPad](evidence/release/iPad.csv) | 54 of 54 layouts and 18 of 18 entry releases. Main-thread dispatch CPU was 135.00 and 274.17 µs. Both stamps were 0.46 ms. |

## Native screen review

The [simulator tour](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50149485136/job/154642973905) captured 27 images in Debug and 27 in Release. Both configurations matched the 18,600-tick golden replay with hash 20ec41eedc13b23c. The [13-image simulator gallery](Captures/README.md) and [source manifest](Captures/manifest.json) replace the prior gallery rejected by the early G1 check. The camera cutout is simulator chrome.

| Device | Layout samples | Entry releases | Dispatch CPU µs | Stamp latency ms |
| --- | ---: | ---: | ---: | ---: |
| [iPhone](evidence/release/iPhone.csv) | 54/54 | 18/18 | 123.54 / 396.79 | 0.27 / 1.29 |
| [SE](evidence/release/SE.csv) | 54/54 | 18/18 | 104.67 / 320.25 | 0.26 / 0.45 |
| [iPad](evidence/release/iPad.csv) | 54/54 | 18/18 | 135.00 / 274.17 | 0.46 / 0.46 |

The [16 live viewport checks](evidence/release/live-views.log) recorded 128 rider labels. iPad retained 909 of 1,376 pt for play, or 66.06%, with 15 pt minimum request text. Narrow Split View showed 2.5 rows below the room. All standard-size lists showed 3.5 rows. These snapshots complement the independent launch series.

## Release invariants

A PASS requires the corresponding observation. BLOCKED indicates missing required evidence, including work still in progress. A failing measurement remains a failure even if a different run passed.

| ID | Status | Evidence |
| --- | --- | --- |
| INV-160 | FAIL | Three five-minute concert and three stress runs required. The p95, peak and per-minute limits remain 16.7 ms, 50 ms and one frame over 33 ms. |
| INV-161 | FAIL | The attribution test requires a single named main-thread span to cover at least half of each long frame. |
| INV-162 | PASS | The initial series recorded all 48 stages, with no play-time art misses or rasterizations. |
| INV-163 | FAIL | [Queue tests](evidence/release/audio-policy.log) passed. Require per-cue wait p99 ≤ 50 ms, max ≤ 150 ms, zero in-play player builds and a landing request within one frame. |
| INV-164 | PASS | [Every captured selection](evidence/release/A-diagnostics.md) matched a layout or a measured frame gap that justified reuse. |
| INV-165 | PASS | [Initial series](evidence/release/A-replays.md) completed 20 fresh launches per configuration. Maximum stamp delay was 1.95 ms in Debug and 0.30 ms in Release. |
| INV-166 | FAIL | See StoreKit below. Each blocking pair needs nine runs including three complete 15-case suites. |
| INV-167 | PASS | [Held-out results](evidence/release/lanterns.log) from 96,000 new pairs match the original first-happy observations byte for byte. |
| INV-168 | PASS | [Decoder tests](evidence/release/swift.log) cover 48 stops, 72 Daily cards and missing, spurious, edited and mistimed declarations. |
| INV-169 | PASS | Quiet copy and per-rule speech passed the Swift properties and D34 checks. Physical VoiceOver review remains separate. |
| INV-170 | PASS | [Identity](../ci/release_identity.py) verifies 0.9.0 (9), ai.foxforgestudio.SeatSwarmPrototype, ai.foxforgestudio.SeatSwarm.fullJourney, non-consumable, local US $5.99, Family Sharing off. |

## StoreKit

The Xcode 26.6 runner initially exposed only iOS 26.2, 26.4.1 and 26.5. Its platform installer returned the existing 26.5 runtime. The new required job selects the latest compatible runtime on the Xcode 27 image. The iOS 26.5 sentinel grants no purchase credit. Its only permitted failure is the recognized configuration or override failure with Code 3 before any purchase.

The [StoreKit observations](evidence/release/storekit/) come from re-parsing the raw log files with narrowly scoped handling for interleaved audio daemon output. iOS 26.2 and iOS 27.2 each completed the nine required runs. The separate 27.2 cold cancellation check failed before checkout. The fixture now awaits a test product of the exact ID and type, starts the store and requires a price before issuing one request. A follow-up run must confirm this change. On 26.5 all ten probes saw only the specified Code 3 setup failure.

The follow-up b525ddb reproduced an empty 27.2 catalog on the first cold process and an unfinished transaction in the last full suite. Both remained failures. The later test host uses a blank window in Debug simulator XCTest only, so the automatic journey listener cannot race with the checkout tested by the case. Manual controllers still present the real ticket. Each new process owns one local catalog and the serial cases reset transaction history. A fresh matrix is required.

The separate [hosted iOS 26.2 suite](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/50149485118/job/154642973125) passed all 15 cases and recorded 11 settlement checks. Two StoreKit finish diagnostics appeared during the forced restore failure. No unfinished transaction remained. An audio daemon timestamp interrupted the ticket export. Reprocessing that original output with strict payload validation recovered [six ticket frames](evidence/release/hosted-tickets.json) with all 18 actions reachable. New test output uses explicit lengths and delimiters. The original job remains red in Actions.

## Stop 9 and the content freeze

Option A is implemented. The Window Table keeps gold through tick 1,201. The street opens at tick 1,200. The result reads “Gold for all happy when the street opens”. Of the 2,000 simulated runs, 352 qualified by tick 1,200 and another 1,151 were first recorded one tick later. This yields 75.15% gold and 96.35% silver or better. The 57.55% tie rate supports the exception under the stated 25% rule. This is a simulation result.

Only the declaration in café 09 changed in the campaign. Two existing gold thresholds also coincide with scripted ticks at stops 17 and 37. Their exact original input files resolve to typed declarations at ticks 1,340 and 2,811. Both meet ordinary rates. Changing either file invalidates the declaration. The holdout only exempts stop 9. There are no new stages, scoring changes, music, price changes or altered free features.

## Rendering study and handoff

The [three trial records](evidence/release/swarm/README.md) include the patches, bake checks and [removal verification](evidence/release/swarm/clean-preflight.log). A prepares textures at entry and reuses them at reset. B adds a background decode barrier. C adds 4,152,280 bytes of atlas data. Only A is installed, provisionally. A performance winner requires passing INV-160 through INV-165 and the lowest worst concert interval. Peak resident memory breaks a tie.

Use the [Mac instructions](../README.md) for a clean launch. Verify the root SHA256SUMS before running tests. Run `make release-check` to reproduce the automated checks. On Linux, macOS-only rows report SKIPPED. On a Mac, unavailable required runtimes block the check. The [static rules](../ci/release_lint.py), [decisions](decisions.md) and [invariants](invariants.md) define the release criteria.

Simon’s [device worksheet](evidence/release/device-pass.csv) and [sandbox worksheet](evidence/release/purchase-pass.csv) are blank. Use Release on hardware. Record the five-minute Instruments trace, listening and VoiceOver results. Complete the [App Store Connect checks](AppStoreConnect-day-one-unlock.md), including the first purchase attachment, agreements, Family Sharing decision and Small Business Program status. Do not record account credentials. The in-app purchase and submission remain with Simon.
