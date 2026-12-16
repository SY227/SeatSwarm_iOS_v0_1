import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class PausedV5Tests: XCTestCase {
    /// Freeze the v0.5 wire format without requiring an installed older app.
    /// Decode with the ordinary envelope checksum and resume again in Build 6.
    func testINV99PhysicalSeatAndSecondResume() throws {
        let old = try StageCatalog.archiveV5(
            at: StageFixtures.root.appendingPathComponent("content/routes-v05.json"))
        let stages = try StageCatalog.load()
        for stage in stages {
            let (prior, mask) = try XCTUnwrap(old[stage.id])
            var donor = State(stage: prior)
            donor.archived = ReplayRules(guarded: donor.commitGuard, mask: mask)
            let leave = prior.events.first { $0.change == .dogOff || $0.change == .skunkOff }
            let pause = (leave?.at ?? 0) + 30
            let pulse = Command(tick: 1, event: .outside)
            donor.advance([pulse.event])
            donor.waitTicks(pause - 1)
            let current = Replay(
                stage: prior, seed: donor.seed, tuning: donor.tuning, commitGuard: donor.commitGuard,
                inputs: [pulse], ticks: pause)
            var raw = try StageFixtures.object(JSONEncoder().encode(current))
            raw.removeValue(forKey: "advisory")
            let v5 = try JSONDecoder().decode(Replay.self, from: StageFixtures.bytes(raw))
            XCTAssertTrue(v5.wasV5)
            let snapshot = try RideSnapshot.capture(donor, trace: v5)
            let loaded = try RideSnapshot.decode(snapshot)
            let restored = try loaded.restore(stage: stage, prior: prior, oldMask: mask)
            var live = restored.room
            XCTAssertNil(live.archived)
            XCTAssertEqual(live.metrics, donor.metrics)
            XCTAssertEqual(live.tick, pause)
            XCTAssertEqual(live.phase, donor.phase)
            for rider in stage.cast {
                let a = donor.seating.seat(of: rider).map { prior.graph[$0] }
                let b = live.seating.seat(of: rider).map { stage.graph[$0] }
                XCTAssertEqual(a?.x, b?.x)
                XCTAssertEqual(a?.y, b?.y)
            }
            let who = Species.cat
            let target = try XCTUnwrap(live.graph.ids.first { live.canMove(who, to: $0) })
            let input = Command(tick: live.tick + 1, event: .drop(who, target))
            live.advance([input.event])
            live.waitTicks(live.tuning.animTicks)
            XCTAssertEqual(live.seating.seat(of: who), target)
            let trace = Replay(
                stage: stage, seed: live.seed, tuning: live.tuning, commitGuard: live.commitGuard,
                inputs: restored.commands + [input], ticks: live.tick, handoffTick: live.handoffTick)
            let bytes = try RideSnapshot.capture(live, trace: trace)
            let again = try RideSnapshot.decode(bytes).restore(stage: stage, prior: prior, oldMask: mask)
            XCTAssertEqual(again.room.hash, live.hash)
        }
    }

    func testINV99UndoOldSwapAfterCheckpointReload() throws {
        let file = StageFixtures.root.appendingPathComponent("content/routes-v05.json")
        let (prior, mask) = try XCTUnwrap(StageCatalog.archiveV5(at: file)[24])
        let live = try XCTUnwrap(StageCatalog.load().first { $0.id == prior.id })
        var donor = State(stage: prior, commitGuard: false)
        donor.archived = ReplayRules(guarded: false, mask: mask)
        let from = try XCTUnwrap(donor.seating.seat(of: .cat))
        let to = try XCTUnwrap(prior.graph.ids.last { $0 != from && !mask.contains($0.raw) })
        let input = Command(tick: 3, event: .drop(.cat, to))
        donor.waitTicks(2)
        donor.advance([input.event])
        donor.waitTicks(donor.tuning.animTicks)
        XCTAssertEqual(donor.metrics.committed, 1)
        let current = Replay(
            stage: prior, seed: donor.seed, tuning: donor.tuning, commitGuard: false,
            inputs: [input], ticks: donor.tick)
        var raw = try StageFixtures.object(JSONEncoder().encode(current))
        raw.removeValue(forKey: "advisory")
        let trace = try JSONDecoder().decode(Replay.self, from: StageFixtures.bytes(raw))
        let bytes = try RideSnapshot.capture(donor, trace: trace, pending: [.drop(.cat, from)])
        let first = try RideSnapshot.decode(bytes).restore(stage: live, prior: prior, oldMask: mask)
        XCTAssertEqual(first.history.depth, 1)
        let mapped = try XCTUnwrap(
            live.graph.ids.first {
                live.graph[$0].x == prior.graph[from].x && live.graph[$0].y == prior.graph[from].y
            })
        XCTAssertEqual(first.pending, [.drop(.cat, mapped)])
        let second = Replay(
            stage: live, seed: donor.seed, tuning: donor.tuning, commitGuard: false,
            inputs: [input], ticks: donor.tick, handoffTick: first.room.handoffTick)
        let saved = try RideSnapshot.capture(first.room, trace: second)
        let resumed = try RideSnapshot.decode(saved).restore(stage: live, prior: prior, oldMask: mask)
        var history = resumed.history
        var log = resumed.commands
        let (restored, _) = try XCTUnwrap(history.rewind(commands: &log))
        XCTAssertTrue(log.isEmpty)
        XCTAssertEqual(restored.handoffTick, 2)
        XCTAssertNil(restored.archived)
        XCTAssertEqual(restored.seating.seat(of: .cat), mapped)
        XCTAssertEqual(restored.graph.count, live.graph.count)
        XCTAssertEqual(restored.metrics.committed, 0)
    }

    /// Recorded Build 5 commands and digests come directly from 997cc8f.
    /// Fold the original per-second .hashes words once to keep the fixture
    /// compact, then independently replay every input and tick here.
    func testBuild5GoldenCommandsAndChecksums() throws {
        struct Witness: Decodable {
            let trace: Replay
            let digest: UInt64
        }
        let root = StageFixtures.root
        let archive = try StageCatalog.archiveV5(at: root.appendingPathComponent("content/routes-v05.json"))
        let bytes = try Data(contentsOf: root.appendingPathComponent("replays/seeds/checkpoints-v05.json"))
        let records = try JSONDecoder().decode([Witness].self, from: bytes)
        XCTAssertEqual(records.compactMap { $0.trace.stageId }, Array(1...48))
        for row in records {
            let id = try XCTUnwrap(row.trace.stageId)
            let (prior, mask) = try XCTUnwrap(archive[id])
            XCTAssertTrue(row.trace.wasV5)
            let hashes = row.trace.hashes(stage: prior, oldMask: mask)
            XCTAssertEqual(hashes.count, row.trace.ticks)
            let basis: UInt64 = 14695981039346656037
            var digest = basis
            for start in stride(from: 0, to: hashes.count, by: Ride.hz) {
                let end = min(start + Ride.hz, hashes.count)
                let block = hashes[start..<end].reduce(basis) { ($0 ^ $1) &* 1099511628211 }
                digest = (digest ^ block) &* 1099511628211
            }
            XCTAssertEqual(digest, row.digest, "Build 5 stop \(id)")
        }
    }
}
