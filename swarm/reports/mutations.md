# Targeted mutation results

**N2 passed.** 23 of 23 changes detected (100.0%). 0 survived. 0 errors. The minimum is 80% with no errors.

Toolchain · Swift version 6.0.3 (swift-6.0.3-RELEASE) · Target: x86_64-unknown-linux-gnu

The unmodified baseline passed all 13 selected XCTest methods. Each trial changes one expression in a temporary package. A kill requires a successful build followed by a failure of the named test. Tool failures and timeouts receive no credit.

This measures detection of the listed hand-selected edits. It does not measure all possible mutations, line coverage, rendering or device behavior. Run `make mutate` to repeat.

| Source | Change | XCTest method | Result |
| --- | --- | --- | --- |
| `Evaluate.swift` | Keep direct sunlight under the stop canopy | `testStopRelaxesWindowAndInterruptsCatBeforeCommit` | Killed |
| `Evaluate.swift` | Ignore one-sided scents | `testPureEvaluationAndProjection` | Killed |
| `Evaluate.swift` | Shorten the chatter radius | `testPureEvaluationAndProjection` | Killed |
| `Evaluate.swift` | Check the wrong sightline | `testPureEvaluationAndProjection` | Killed |
| `Evaluate.swift` | Require the same duck on both sides | `testPureEvaluationAndProjection` | Killed |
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
