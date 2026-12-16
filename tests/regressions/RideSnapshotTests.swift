import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class RideSnapshotTests: XCTestCase {
    /// INV-42. Resume during a live swap, a queued replacement and a later
    /// scenery phase. Also deliver the touch released between two ticks.
    func testPausedRideMatchesUninterruptedHash() throws {
        let stages = try StageCatalog.load()
        let stage = try XCTUnwrap(stages.first { !$0.isTutorial && $0.timeline.count > 2 })
        let wave = stage.timeline[1].at
        let initial = State(stage: stage, seed: UInt64.max, commitGuard: false)
        let (rider, target, alternative) = try firstPair(initial)
        let busy = max(initial.tuning.confirmTicks, initial.tuning.cancelTicks) + 3
        let inputs: [Int: [InputEvent]] = [
            1: [.drop(rider, target)], 2: [.confirm(rider)],
            busy: [.drop(rider, alternative)], busy + 1: [.outside],
            100: [.undo], wave + 3: [.outside], wave + 4: [.drop(rider, target)],
        ]
        var uninterrupted = initial
        for tick in 1...stage.duration { uninterrupted.advance(inputs[tick] ?? []) }
        for pause in [1, busy, wave + 3] {
            var source = initial
            var commands = [Command]()
            for tick in 1...pause {
                let events = inputs[tick] ?? []
                commands.append(contentsOf: events.map { Command(tick: tick, event: $0) })
                source.advance(events)
            }
            let trace = Replay(
                stage: stage, seed: source.seed, tuning: source.tuning, commitGuard: source.commitGuard,
                inputs: commands, ticks: pause)
            let data = try RideSnapshot.capture(source, trace: trace, pending: inputs[pause + 1] ?? [])
            let snapshot = try RideSnapshot.decode(data)
            XCTAssertEqual(snapshot.stageID, stage.id)
            let result = try snapshot.restore(stage: stage)
            XCTAssertEqual(result.commands, commands)
            XCTAssertEqual(result.pending, inputs[pause + 1] ?? [])
            var resumed = result.room
            XCTAssertEqual(source.hash, resumed.hash)
            XCTAssertEqual(source.seating, resumed.seating)
            XCTAssertEqual(source.buffered, resumed.buffered)
            resumed.advance(result.pending)
            while !resumed.ended { resumed.advance(inputs[resumed.tick + 1] ?? []) }
            XCTAssertEqual(resumed.hash, uninterrupted.hash)
            XCTAssertThrowsError(try snapshot.restore(stage: .legacy))
            XCTAssertThrowsError(try RideSnapshot.decode(data.dropLast()))
            var corrupt = try StageFixtures.object(data)
            corrupt["checksum"] = 0
            XCTAssertThrowsError(try RideSnapshot.decode(StageFixtures.bytes(corrupt)))
        }
    }

    func testResumeKeepsElapsedSettleTime() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.isTutorial })
        var room = State(stage: stage)
        let target = try XCTUnwrap(room.seating.seat(of: .owl))
        let move = Command(tick: 1, event: .drop(.duckling, target))
        room.advance([move.event])
        room.waitTicks(room.tuning.animTicks + Ride.hz)
        let replay = Replay(
            stage: stage, seed: room.seed, tuning: room.tuning, commitGuard: room.commitGuard,
            inputs: [move], ticks: room.tick)
        let data = try RideSnapshot.capture(room, trace: replay)
        let result = try RideSnapshot.decode(data).restore(stage: stage)
        XCTAssertEqual(result.rules.settledTicks, Ride.hz + 1)
        XCTAssertFalse(result.rules.finished(result.room))
        let mismatched = Replay(
            stage: stage, seed: room.seed, tuning: room.tuning, commitGuard: room.commitGuard,
            inputs: [], ticks: room.tick)
        let bad = try RideSnapshot.capture(room, trace: mismatched)
        XCTAssertThrowsError(try RideSnapshot.decode(bad).restore(stage: stage))
    }
}
