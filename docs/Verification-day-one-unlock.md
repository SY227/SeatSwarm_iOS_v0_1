# Seat Swarm · Full Journey verification

**0.7.0 · Build 7**  |  **All 13 automated invariants passed**  |  **Release approval pending**

The first eight stops are free. Continuing from Last Stop by the Sea to The Window Table shows a ticket before stop 9. A single non-consumable purchase opens all 40 remaining stops as the player reaches them. Back to map leaves the save and paused ride intact. Daily Seat, its archive, the album, Settings and accessibility controls stay free.

## 1 · Delivery

- [day-one-unlock](https://github.com/SY227/SeatSwarm_iOS_v0_1/tree/day-one-unlock) starts at [bfba558](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/bfba55879ee3b448a53b760b2d5c4544a0072133) on `ost-v2-integration`. Only the new branch was published.
- Version 0.7.0 and build number 7 identify this iteration. The playable sources and Xcode project match the [capture commit](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/360f800f9d97d507895a90f53313060822e0afbb). The [manifest](Captures/manifest.json) pins the 13 Release screenshots to this input digest, `88e48ef7df3b73ff2fdc895feeddba2d8f9d734eac3658799c838fc075943899`.
- Use the checksum at delivery to verify the entire ZIP. Inside the archive, run <code>shasum -a 256 --quiet -c SHA256SUMS</code> to check every payload. The final commit and ZIP digest are outside the archive to avoid self-reference.
- Product `ai.foxforgestudio.SeatSwarm.fullJourney` uses the existing [local configuration](../config/Journey.storekit). The US launch target is $5.99. StoreKit supplies the localized price. No store account was changed.

## 2 · Baseline and final checks

The [baseline Swift run](evidence/day-one-unlock/swift-before.log) passed 154 tests and `make verify`. That build had no hosted purchase suite. Its purchase behavior below comes from code inspection. Build 7 passed [161 tests and four mutation controls](evidence/day-one-unlock/portable.log) and [make verify](evidence/day-one-unlock/verify-after.log). Run the complete Mac sequence with `make unlock-check`. The table links each result to the underlying CI and workspace evidence. The [acceptance register](evidence/day-one-unlock/acceptance.csv) separates automated checks from physical testing.

| Invariant | Baseline at bfba558 | Build 7 observation | Result |
| --- | --- | --- | --- |
| INV-133 · One access policy | Separate preview and purchase flags | The enum has free, full journey, preview and Arcade states. The [property tests](../tests/properties/INV-133.swift) exercise 3,072 combinations. | Pass |
| INV-134 · Free bus | Code used stop > 8 | Every combination at stops 1–8 avoids the gate. | Pass |
| INV-135 · Later stops | Gate present in Release | Exactly 40 gated combinations, one unpaid story entry per stop 9–48. Daily, tour, active room and non-story cases stay open. | Pass |
| INV-136 · Daily archive | Daily route exempt | Checked 1,000,001 date indices per entitlement, plus all four playable Daily families. | Pass |
| INV-137 · Album | Album available through Daily Seat | [Hosted entry tests](evidence/day-one-unlock/entry.log) opened Daily Seat, switched to the album and checked five sections at all three widths. The [progress tests](../tests/regressions/PassProgressTests.swift) retain 48 gold awards and all story stamps across loss of access. | Pass |
| INV-138 · Entry only | INV-74 checked input order | Access is checked before scene reset or checkpoint restore. The hosted stop 9 test leaves the previous room and journey bytes intact. | Pass |
| INV-139 · Decline and errors | Map dismissal covered by INV-41 | Cancel, failure, pending, empty and unverified results retain the stop 9 snapshot and journey. See the purchase inventory for checkout coverage. | Pass |
| INV-140 · Migration | No Build 6 to Build 7 regression | A synthetic Build 6 format fixture with its own checksum reloads 24 lanterns and player preferences, replays 1–8 and re-encodes byte-for-byte. Daily and album flags remain enabled. | Pass |
| INV-141 · Restore | Empty scans could remove ownership | Empty, failed and unverified reads retain a verified pass. Only a verified revocation of the active receipt can remove it. The hosted suite tested empty and owned accounts, sync failure and a refund. | Pass |
| INV-142 · Neutral ticket | Plain card with three actions | UL-1 through UL-7 check the buy, restore and map actions, price source, StoreKit isolation, naming, notifications and pressure language. | Pass |
| INV-143 · Clear play area | Paused Settings could expose the store | Purchase actions are restricted to non-room Settings and the ticket. Six new UIKit frames verify 18 button labels and hit targets. The archived gameplay frame checks also passed. | Pass |
| INV-144 · Arcade | Compile check only | The Release app links StoreKit. The Arcade build grants access and has no StoreKit link or undefined StoreKit symbol in otool and nm output. | Pass |
| INV-145 · Freeze | Six venues and 48 stops | 445 parent files pinned, including all 72 installed sound paths with manifest. Seven app, policy and project inputs reviewed separately. No new content or OST edits. | Pass |

The album has no paid tab. A player can open all five sections and earn all four Daily family stickers for free. Journey gold stickers still require playing their respective stops under INV-96. Earning the entire journey collection from a new free save would conflict with locking stops 9–48. Previously earned items remain visible.

**Evidence.** Compare the [original package](evidence/day-one-unlock/package-before.log) with the [current package and lints](evidence/day-one-unlock/package-after.log), [link checks](evidence/day-one-unlock/binaries.log), [frame geometry](evidence/day-one-unlock/tickets.json) and [frame results](evidence/day-one-unlock/frames.log). A stale Build 6 gallery correctly failed INV-75 during development. The replacement uses the new simulator tour. Captures of the [iPhone](evidence/day-one-unlock/ticket-iPhone.jpg), [SE](evidence/day-one-unlock/ticket-SE.jpg) and [iPad](evidence/day-one-unlock/ticket-iPad.jpg) are rendered UIKit test views at specified widths. Physical VoiceOver testing is still open. The original v0.6 profiles were rechecked for all three device sizes. Build 7 also supplied [54 new gameplay frames apiece](evidence/day-one-unlock/gameplay.log) for the iPhone and SE profiles. [Debug and Release](evidence/day-one-unlock/simulator.log) both replayed 18,600 ticks with digest `20ec41eedc13b23c` and captured 27 screens each. [The clean-archive run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49994444963/job/154105613160) supplied the gallery after a separate capture job timed out.

[Ride verification](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49997775383) and [Day-one unlock](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49997775484) passed at 0b62742. The [archive replay](evidence/day-one-unlock/archive-replay.log), [package verification](evidence/day-one-unlock/ci-package.log) and [unlock checks](evidence/day-one-unlock/ci-unlock.log) refer to that tested revision. The delivery commit adds the report, logs, frame records and refreshed checksums. No executable sources, tests or settings changed after that run.

**Soundtrack preservation.** Both Make targets passed. Compare [OST before](evidence/day-one-unlock/book-before.log) and [after](evidence/day-one-unlock/book-after.log), plus [integration before](evidence/day-one-unlock/integration-before.log) and [after](evidence/day-one-unlock/integration-after.log). The older OST inventory checks hash the entire parent app. [The scope check](../ci/unlock_scope.py) first validates the live tree against the parent inventory and seven approved changes, then supplies the original app inputs to those legacy checks in a temporary tree with the unchanged soundtrack and tools. The [hosted audio run](evidence/day-one-unlock/preservation-ci.log) also remeasures audio. The inherited INV-110 listening decision remains open. This update makes no new listening claim.

## 3 · Purchase paths

The original store had no transaction logs. The [hosted cases](evidence/day-one-unlock/storekit.log) exercise the local catalog and signed test transactions. Injected responses are identified individually. Physical purchase UI, account authentication, real network transitions and reinstall behavior remain open.

| Player action | Baseline behavior from inspection | Build 7 coverage |
| --- | --- | --- |
| Buy from the ticket | Purchase followed by a new scan | `testPurchaseOpensStopNine` compares the price with StoreKit, checks the callback, count and access. The separate entry test presents the ticket. The additional `testTicketTapStartsThePaidRoom` taps the actual UIKit button, waits for stop 9, checks the saved journey and counts one transaction. A continuous on-device walkthrough is step 4. |
| Restore an owned purchase | Explicit sync, then scan | `testRestoreOwned` uses a second store after purchase and checks “Your full journey is restored.” Reinstall is device step 7. |
| Restore with an empty account | Empty scan locked the journey | `testRestoreEmpty` checks “No full journey was found for this Apple Account.” Device step 8 uses a separate clean account. |
| Cancel | Returned silently for a cancelled result | `testCancelIsSilent` injects the cancelled checkout result after product lookup and checks silence, no transaction and unchanged files. The Apple sheet is step 3. |
| Pending and approval | Pending message and update listener | `testPendingThenApproved` enables Ask to Buy, checks the waiting message and approves the pending transaction. |
| Purchase failure | Generic saved-progress message | `testPurchaseFailure` injects purchaseNotAllowed after product lookup. It checks the message, gate and progress files. |
| Offline purchase and launch | Scanned at startup, then loaded price | `testOfflineKnownAndNew` injects a network failure for a new buyer and reads a local receipt on returning launch without sync. Real airplane mode and force quit are steps 5–6. |
| Already owned | Could enter checkout again | `testAlreadyOwned` checks two requests against the same entitlement and verifies unchanged transaction IDs. |
| Refund | Rescanned all entitlements | `testRefundRelocks` requests a local refund, then tests all 48 stop decisions and unchanged save files. |
| Restore error | Failed sync showed an error | `testRestoreFailurePreservesOwnership` injects a network error after purchase. The pure model also tests an empty refresh. |
| Resume a paid checkpoint | Entry checked before restoring the room | A decoded stop 9 snapshot cannot bypass the gate. A restart after revocation preserves its checkpoint. Resuming play within an already running room keeps that room open. |
| Main menu Settings | Purchase actions also available from pause | UIKit tests tap both Settings callbacks and check the purchased label at all three widths. A successful sandbox purchase and the purchased label remain part of step 4. |
| Debug and Arcade | Preview by default, Arcade always open | Debug with `-store` exercises the gate. The hosted suite checks default preview, and the Arcade binary and access table are checked separately. |

## 4 · StoreKit and CI

[The full Mac run](https://github.com/SY227/SeatSwarm_iOS_v0_1/actions/runs/49997775484/job/154116441316) at [0b62742](https://github.com/SY227/SeatSwarm_iOS_v0_1/commit/0b627420faaee6feedb73dc133d1baafa13d861a) passed `make unlock-check`. The [Mac log](evidence/day-one-unlock/mac-check.log) records all four mutation rejections and the register refresh. Xcode 26.2 ran 11 transaction tests plus four entry and layout tests on an iPhone 17 Pro simulator with iOS 26.2. All 15 passed. All 11 settlement checks found zero unfinished Full Journey transactions. The actual purchase button opened stop 9 and retained the same journey data.

**Why the suite changed.** The [first passing run](evidence/day-one-unlock/storekit-first-pass.log) on iOS 26.2 reported four transaction finishing errors. The [next run](evidence/day-one-unlock/storekit-isolation.log) exposed two failures when consecutive tests cleared purchase history. Refund found no transaction and owned restore saw an empty account. The test setup now waits for both the isolated session and the host receipt to become empty. Purchase checks wait for the verified receipt before refund or restore. The [final hosted log](evidence/day-one-unlock/storekit.log) contains zero failures and no transaction finishing errors. These changes are confined to tests.

The first run on Xcode 26.6 and iOS 26.5 [failed to save the test configuration](evidence/day-one-unlock/storekit-runtime-26.5.log) with SKInternalErrorDomain code 3. The [Apple Developer Forums discussion](https://developer.apple.com/forums/thread/826971) describes this CLI failure. The suite now stops before checkout if the local test session cannot disable dialogs. The product fixture is present only in the test bundle. For an isolated rerun on a Mac with Xcode and an installed iPhone runtime, run the following from the project root.

```bash
make unlock-store
make unlock-check
```

Use `make run-store` for a Debug gate walkthrough. To interact with simulated purchasing select **LocalStore** in Xcode. The ordinary Debug scheme opens in preview. Use a signed Release on Simon’s phone without the local test fixture for the device pass.

[Unlock CI](../.github/workflows/unlock.yml) uses read-only repository permissions. UG-1 runs the seven static checks. UG-2 runs the Swift package. UG-3 checks hosted transactions and layout. UG-4 rejects an early gate, a paid Daily Seat, an in-room gate and an empty restore that erases ownership. UG-5 checks Release, Arcade, checksums and audio alongside [Ride verification](../.github/workflows/verify.yml). The logs here are selected output from matching jobs, with the job numbers retained. The complete test results are in the workflow artifacts.

## 5 · Three variants

Changed lines are additions plus deletions under `app/` relative to the same baseline. A and B were built on disposable local branches and replayed by applying their patches to bfba558 in CI. Both stopped at their first failed lint after Swift tests passed. See the [patches, trial logs and deletion record](evidence/day-one-unlock/swarm/).

| Trial | App lines | Automated result | Disposition |
| --- | ---: | --- | --- |
| A · Original gate | 0 | 155 tests passed. Failed INV-133/141 at the Boolean policy. | Deleted `e8dfd8bf46ce7b61320782e9008d8eaf5c69cdb0` |
| B · Typed entitlement | 152 | 161 tests passed. Failed D56 at the original card. | Deleted `036ae998c0518f4bf0cd245baea10a3155d74a8a` |
| C · Entitlement and ticket | 358 | 161 tests, 4 mutation controls and 6 ticket layouts passed. The [complete Mac gate](evidence/day-one-unlock/mac-check.log) passed with all 15 hosted tests. | Kept on `day-one-unlock` |

Only C met the access and card requirements together. The ticket reuses the existing harbor and stamp art. The title, purchase, Restore purchases and Back to map stay in a fixed reading order. Large text can scroll.

## 6 · Decisions for Simon

- **Family Sharing** remains off in the local file. Decide separately before enabling it in App Store Connect.
- **Price loading** keeps “Unlock full journey” active while StoreKit loads. It changes to “Unlock for” plus the storefront price in place. A lookup failure only shows a message after an explicit action.
- **Device pass** remains open. Use the [nine-step worksheet](evidence/day-one-unlock/device-pass.csv) on a dedicated sandbox install. Record the phone, iOS, date, build and result. Reinstalling the test app can remove its local data. Use the [App Store Connect checklist](AppStoreConnect-day-one-unlock.md) before submission.

## 7 · Acceptance and limits

| Criterion | Result | Evidence |
| --- | --- | --- |
| AC-25 · Branch and scope | Pass | Parent bfba558, unchanged soundtrack and product files. |
| AC-26 · Invariants | Pass for automation | The register above covers INV-133 through INV-145. INV-137 means full album access with awards earned through their original routes. |
| AC-27 · Purchase coverage | Pass for automation | Eleven StoreKit tests plus four entry and layout tests. Device-only cases are marked in the inventory. |
| AC-28 · Mutation rejection | Pass | Four isolated regressions failed at their intended assertions on macOS and Linux. |
| AC-29 · Ticket | Pass for automation | Three device widths, two text sizes, three actions. Physical VoiceOver remains open. |
| AC-30 · Variants | Pass | C kept, local A and B removed with patches and SHAs. |
| AC-31 · Handoff | Pass | Blank device worksheet and account checklist included. |
| AC-32 · Authority | Pass | Published only to the requested branch. No submission. |

**D59 is open.** The sandbox purchase sheet, on-device receipt persistence, airplane mode, reinstall, real account restore and VoiceOver need Simon’s Release pass before launch.

No merge, tag, production purchase, external testing, App Store Connect edit, TestFlight upload or App Store submission was performed. Simon controls release and merging. The full archive contains the Xcode project, resources, tests, evidence and SHA256SUMS. Build and sign on a Mac for a physical iPhone.
