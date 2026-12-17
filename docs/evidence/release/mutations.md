# Targeted mutation results

**N2 passed.** 115 of 115 changes detected (100.0%). 0 survived. 0 errors. The minimum is 100% with no errors.

Toolchain · Swift version 6.0.3 (swift-6.0.3-RELEASE) · Target: x86_64-unknown-linux-gnu

The unmodified baseline passed all 54 selected XCTest methods. Each trial changes one expression in a temporary package. A kill requires a successful build followed by a failure of the named test. Tool failures and timeouts receive no credit.

This measures detection of the listed hand-selected edits. It does not measure all possible mutations, line coverage, rendering or device behavior. Run `make mutate` to repeat.

| Source | Change | XCTest method | Result |
| --- | --- | --- | --- |
| `Evaluate.swift` | Keep direct sunlight under the stop canopy | `testStopRelaxesWindowAndInterruptsCatBeforeCommit` | Killed |
| `Evaluate.swift` | Ignore the skunk's scent | `testPureEvaluationAndProjection` | Killed |
| `Evaluate.swift` | Shorten the chatter radius | `testPureEvaluationAndProjection` | Killed |
| `Evaluate.swift` | Let the wrong passenger obscure the view | `testPureEvaluationAndProjection` | Killed |
| `Evaluate.swift` | Count any neighbor as family | `testPureEvaluationAndProjection` | Killed |
| `Evaluate.swift` | Give wishes the weight of needs | `testPureEvaluationAndProjection` | Killed |
| `Commit.swift` | Block neutral venue changes | `testPreviewAndCommitAgreeWithBothPartsOfTheGuard` | Killed |
| `Commit.swift` | Block neutral displaced riders | `testPreviewAndCommitAgreeWithBothPartsOfTheGuard` | Killed |
| `Commit.swift` | Retain consumed undo history | `testUndoRestoresEveryLegalOpeningMove` | Killed |
| `Commit.swift` | Lose a pending return on undo | `testFreedSeatSurvivesArrivalPreviewAndUndo` | Killed |
| `Buffer.swift` | Close cancellation one tick early | `testEdges` | Killed |
| `Buffer.swift` | Close confirmation one tick early | `testEdges` | Killed |
| `Buffer.swift` | Expire buffered drops one tick early | `testBusyRetryWindowIncludesTheLastTick` | Killed |
| `Buffer.swift` | Shorten seat grace | `testFreshlyOccupiedAndFreedSeatGrace` | Killed |
| `Buffer.swift` | Allow a player to interrupt a commit | `testPlayerCannotPreemptACommit` | Killed |
| `Step.swift` | Skip the canopy interrupt | `testStopRelaxesWindowAndInterruptsCatBeforeCommit` | Killed |
| `Step.swift` | Reduce advance warning to one second | `testEveryScriptedChangeAnnouncedAndRateLimited` | Killed |
| `Step.swift` | Process transit one tick late | `testFreedSeatSurvivesArrivalPreviewAndUndo` | Killed |
| `Step.swift` | Ignore a swap at the change tick | `testChangesDoNotLeaveAffectedPassengerInFlight` | Killed |
| `Replay.swift` | Accept a future version | `testTruncationAndMalformedRecords` | Killed |
| `Replay.swift` | Accept other venues | `testTruncationAndMalformedRecords` | Killed |
| `Replay.swift` | Accept out-of-order inputs | `testTruncationAndMalformedRecords` | Killed |
| `Replay.swift` | Replay inputs one tick late | `testReplayMatchesLiveEveryTick` | Killed |
| `Stage.swift` | Drop one contact from each neighboring group | `testGraphTopology` | Killed |
| `Stage.swift` | Accept a one-way edge to an isolated seat | `testMalformedStageValidation` | Killed |
| `Stage.swift` | Accept a happiness target over 100 percent | `testMalformedStageValidation` | Killed |
| `Stage.swift` | Accept retired data | `testMalformedStageValidation` | Killed |
| `Stage.swift` | Accept an invalid light level | `testMalformedStageValidation` | Killed |
| `stageio/StageCatalog.swift` | Leak raw decoding errors | `testMalformedStageValidation` | Killed |
| `Step.swift` | Show the scenery cue one tick late | `testSceneryTelegraphs` | Killed |
| `Step.swift` | Advance the exterior one tick early | `testSceneryTelegraphs` | Killed |
| `Evaluate.swift` | Disable the systemic open-view rule | `testSceneryChangesOnlyWithSystemicView` | Killed |
| `Replay.swift` | Leave the stage and scenery out of the state hash | `testHashIncludesScenery` | Killed |
| `flow/Journey.swift` | Lock the next unfinished stage | `testLinearUnlocks` | Killed |
| `flow/Journey.swift` | Skip the menu after the opening | `testTransitionTable` | Killed |
| `flow/Journey.swift` | Open settings instead of the journey map | `testTransitionTable` | Killed |
| `flow/Journey.swift` | Allow Continue before a save exists | `testTransitionTable` | Killed |
| `flow/Journey.swift` | Accept future save versions | `testSaveIntegrity` | Killed |
| `flow/Journey.swift` | Ignore a mismatched save checksum | `testSaveIntegrity` | Killed |
| `flow/Journey.swift` | Forget accessibility or sound options on load | `testSaveIntegrity` | Killed |
| `flow/Journey.swift` | Replace a completed stage's best result with a worse replay | `testEndingThreshold` | Killed |
| `flow/Journey.swift` | Move the lantern ending past the exact threshold | `testEndingThreshold` | Killed |
| `flow/Journey.swift` | Replay mistakenly proceeds to another room | `testReplaysReturnToMap` | Killed |
| `flow/Journey.swift` | A replay replaces a better lantern result | `testReplaysReturnToMap` | Killed |
| `flow/Journey.swift` | Exclude the hundredth lantern | `testLanternCutoffAndReplayEnding` | Killed |
| `flow/Journey.swift` | Deny the last par swap | `testLanternBandsAndPauseOptions` | Killed |
| `flow/Journey.swift` | Exclude exact silver thresholds | `testLanternBandsAndPauseOptions` | Killed |
| `Preview.swift` | Guarantee the last drop | `testINV64HorizonBoundaries` | Killed |
| `Preview.swift` | Ignore the last tick of exterior drift | `testINV64HorizonBoundaries` | Killed |
| `Preview.swift` | Ignore the last tick of a scheduled event | `testStopAndBusyPrompts` | Killed |
| `Preview.swift` | Ignore local pending touches | `testStopAndBusyPrompts` | Killed |
| `Preview.swift` | Drop confirm from prediction horizon | `testINV64HorizonBoundaries` | Killed |
| `flow/RuleReadout.swift` | Inflate preview count | `testINV64HorizonBoundaries` | Killed |
| `flow/RuleReadout.swift` | Remove onboarding before the first landing | `testINV70InstructionLivesUntilLanding` | Killed |
| `flow/MarkerLayout.swift` | Lose pips on lower edge | `testMarkerBoundsAndUnhappyOnly` | Killed |
| `flow/MarkerLayout.swift` | Allow ticket to touch play | `testMarkerBoundsAndUnhappyOnly` | Killed |
| `flow/SignLayout.swift` | No tablet scaling | `testSignScaleAndDirtyCache` | Killed |
| `flow/SignLayout.swift` | Reuse layout after moving a seat | `testSignScaleAndDirtyCache` | Killed |
| `stageio/DailySeat.swift` | Offer while playing | `testNoPurchaseDuringPlay` | Killed |
| `stageio/DailySeat.swift` | Lock old entries | `testArchiveNeverExpires` | Killed |
| `stageio/DailySeat.swift` | Repeat daily deals | `testDailyValidity` | Killed |
| `flow/RideHistory.swift` | Limit undo to four gestures | `testUndoRestoresExactPreGestureHashes` | Killed |
| `flow/RideHistory.swift` | Leak gestures into the saved trace | `testUndoRestoresExactPreGestureHashes` | Killed |
| `flow/RideRules.swift` | Repeat second hint | `testOneTapAdvancesOneRungFromTheVisibleHint` | Killed |
| `flow/RideRules.swift` | Give answer as first clue | `testOneTapAdvancesOneRungFromTheVisibleHint` | Killed |
| `flow/VoiceAllocator.swift` | Allow a fourth simultaneous voice | `testINV72DuckingAndVoiceLimit` | Killed |
| `flow/VoiceAllocator.swift` | Under-duck the music | `testINV72DuckingAndVoiceLimit` | Killed |
| `flow/VoiceAllocator.swift` | Delay voice priority | `testINV72DuckingAndVoiceLimit` | Killed |
| `flow/VoiceAllocator.swift` | Repeat settled swell | `testINV72SwellOnlyOncePerSettle` | Killed |
| `flow/VoiceAllocator.swift` | Let chatter displace stamps | `testINV72BurstRetainsEveryStamp` | Killed |
| `stageio/StageCurve.swift` | Forbid the two-move growth allowance | `testINV60CurveLawAndOpening` | Killed |
| `stageio/StageCurve.swift` | Allow a double par jump | `testINV60CurveLawAndOpening` | Killed |
| `stageio/StageCurve.swift` | Reject the opening pair | `testINV60CurveLawAndOpening` | Killed |
| `flow/MarkerLayout.swift` | Ignore the last narrow gutter | `testINV87EveryGutterAndClippedRider` | Killed |
| `flow/MarkerLayout.swift` | Collapse the top margin | `testINV87EveryGutterAndClippedRider` | Killed |
| `flow/MarkerLayout.swift` | Mark happy riders too | `testINV87NarrowRegressionSweep` | Killed |
| `stageio/DailySeat.swift` | Lose par twelve | `testDailyValidity` | Killed |
| `stageio/DailySeat.swift` | Hide daily by default | `testArchiveNeverExpires` | Killed |
| `stageio/DailySeat.swift` | Preview unfinished dates | `testArchiveNeverExpires` | Killed |
| `stageio/StickerAlbum.swift` | Give a pair a chain sticker | `testINV96PermanentAlbum` | Killed |
| `stageio/StickerAlbum.swift` | Issue daily gold | `testINV96PermanentAlbum` | Killed |
| `stageio/StickerAlbum.swift` | Duplicate album awards | `testINV96PermanentAlbum` | Killed |
| `core/LanternBar.swift` | Lose exact gold | `testINV84HumanTiming` | Killed |
| `core/LanternBar.swift` | Lose exact silver | `testINV84HumanTiming` | Killed |
| `core/LanternBar.swift` | Unsolved board earns silver | `testINV84HumanTiming` | Killed |
| `flow/Journey.swift` | Postcard sends players home | `testINV89EveryScreenHasBack` | Killed |
| `flow/Journey.swift` | Opening Back bypasses menu | `testINV89EveryScreenHasBack` | Killed |
| `flow/RideRules.swift` | Record last happy time | `testFirstHappyIsStableThroughSaveAndUndo` | Killed |
| `flow/RideRules.swift` | Record time late | `testFirstHappyIsStableThroughSaveAndUndo` | Killed |
| `flow/ExperienceFlags.swift` | Keep playing authorizes restart | `testConfirmationIsOneShotAndDefaultsToKeep` | Killed |
| `flow/ExperienceFlags.swift` | Restart twice | `testConfirmationIsOneShotAndDefaultsToKeep` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the DailySeat switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the Album switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the Chains switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the Story switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the Juice switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the Surprises switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the Lessons switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/ExperienceFlags.swift` | Ignore the Completion switch | `testAllFeaturesOptOutSeparately` | Killed |
| `flow/StoryBook.swift` | Shorten surprise lead | `testINV94OnlyCampaignSurprisesWithLeadAndAffordableSolution` | Killed |
| `flow/StoryBook.swift` | Start surprise on first bus | `testINV94OnlyCampaignSurprisesWithLeadAndAffordableSolution` | Killed |
| `flow/StoryBook.swift` | Ignore first exchange | `testINV98SkippingCannotLoseAnAward` | Killed |
| `flow/StoryBook.swift` | Repeat stamps | `testINV98SkippingCannotLoseAnAward` | Killed |
| `Commit.swift` | Choose the furthest empty seat | `testINV83ReturnChoosesClosestEmptySlot` | Killed |
| `Commit.swift` | Return without boarding | `testINV83ReturnChoosesClosestEmptySlot` | Killed |
| `FloorPlan.swift` | Shift slots right | `testINV81DistinctSeatInventory` | Killed |
| `flow/LandingFeel.swift` | Cancel the wrong drop | `testINV82EveryReleaseHasOneResult` | Killed |
| `flow/LandingFeel.swift` | Lose outside cue | `testINV82EveryReleaseHasOneResult` | Killed |
| `flow/LandingFeel.swift` | Delay demo by a tick | `testINV90FirstAppearanceAndIdleBoundary` | Killed |
| `flow/LandingFeel.swift` | Skip pending glyphs | `testINV90FirstAppearanceAndIdleBoundary` | Killed |
| `flow/LandingFeel.swift` | Repeat first lesson | `testINV90FirstAppearanceAndIdleBoundary` | Killed |
| `flow/LandingFeel.swift` | Deliver late stamp | `testINV92And93OnlyCommitsCanCascade` | Killed |
| `flow/LandingFeel.swift` | Disable every chain | `testINV92And93OnlyCommitsCanCascade` | Killed |
| `flow/LandingFeel.swift` | Ignore chain preference | `testINV92And93OnlyCommitsCanCascade` | Killed |
| `flow/LandingFeel.swift` | Fire a spark without a chain | `testINV92And93OnlyCommitsCanCascade` | Killed |
