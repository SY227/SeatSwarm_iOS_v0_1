# Targeted mutation results

**N2 passed.** 33 of 33 changes detected (100.0%). 0 survived. 0 errors. The minimum is 90% with no errors.

Toolchain · Swift version 6.0.3 (swift-6.0.3-RELEASE) · Target: x86_64-unknown-linux-gnu

The unmodified baseline passed all 18 selected XCTest methods. Each trial changes one expression in a temporary package. A kill requires a successful build followed by a failure of the named test. Tool failures and timeouts receive no credit.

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
| `Commit.swift` | Lose a pending return on undo | `testAReservedSeatSurvivesArrivalPreviewAndUndo` | Killed |
| `Buffer.swift` | Close cancellation one tick early | `testEdges` | Killed |
| `Buffer.swift` | Close confirmation one tick early | `testEdges` | Killed |
| `Buffer.swift` | Expire buffered drops one tick early | `testBusyRetryWindowIncludesTheLastTick` | Killed |
| `Buffer.swift` | Shorten seat grace | `testFreshlyOccupiedAndFreedSeatGrace` | Killed |
| `Buffer.swift` | Allow a player to interrupt a commit | `testPlayerCannotPreemptACommit` | Killed |
| `Step.swift` | Skip the canopy interrupt | `testStopRelaxesWindowAndInterruptsCatBeforeCommit` | Killed |
| `Step.swift` | Reduce advance warning to one second | `testEveryScriptedChangeAnnouncedAndRateLimited` | Killed |
| `Step.swift` | Process transit one tick late | `testAReservedSeatSurvivesArrivalPreviewAndUndo` | Killed |
| `Step.swift` | Ignore a swap at the change tick | `testChangesDoNotLeaveAffectedPassengerInFlight` | Killed |
| `Replay.swift` | Accept a future version | `testTruncationAndMalformedRecords` | Killed |
| `Replay.swift` | Accept other venues | `testTruncationAndMalformedRecords` | Killed |
| `Replay.swift` | Accept out-of-order inputs | `testTruncationAndMalformedRecords` | Killed |
| `Replay.swift` | Replay inputs one tick late | `testReplayMatchesLiveEveryTick` | Killed |
| `Stage.swift` | Drop one contact from each neighboring group | `testGraphTopology` | Killed |
| `Stage.swift` | Accept a one-way edge to an isolated seat | `testMalformedStageValidation` | Killed |
| `Stage.swift` | Accept a happiness target over 100 percent | `testMalformedStageValidation` | Killed |
| `Stage.swift` | Allow an occupied reservation | `testMalformedStageValidation` | Killed |
| `Stage.swift` | Accept an invalid light level | `testMalformedStageValidation` | Killed |
| `stageio/StageCatalog.swift` | Leak raw decoding errors | `testMalformedStageValidation` | Killed |
| `Step.swift` | Show the scenery cue one tick late | `testSceneryTelegraphs` | Killed |
| `Step.swift` | Advance the exterior one tick early | `testSceneryTelegraphs` | Killed |
| `Evaluate.swift` | Disable the systemic open-view rule | `testSceneryChangesOnlyWithSystemicView` | Killed |
| `Replay.swift` | Leave the stage and scenery out of the state hash | `testHashIncludesScenery` | Killed |
