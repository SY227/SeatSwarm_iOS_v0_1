import Foundation
import StageIO
import XCTest
@testable import SeatCore

final class StageStreamTests: XCTestCase {
    /// All layouts and both guard states. A replay runs the exact command
    /// sequence against the same validated stage. Only the run seed varies.
    func testPerStageTouchLogsAndCorruptions() throws {
        let stages = try StageCatalog.load()
        var total = 0
        for stage in stages {
            for guarded in flags {
                let seed = UInt64(stage.id) &* 4_227
                let limit = deep ? stage.duration : min(stage.duration, 1_800)
                var world = State(stage: stage, seed: seed, commitGuard: guarded)
                var stream = TouchStream(seed: seed)
                var log = [Command]()
                var hashes = [UInt64]()
                while world.tick < limit {
                    let before = world
                    let events = stream.events(for: world)
                    log += events.map { Command(tick: world.tick + 1, event: $0) }
                    world.advance(events)
                    if let issue = Audit.check(before, world) {
                        let path = try Counterexample.save(world, failure: issue, log: log)
                        return XCTFail(
                            "\(issue), stage \(stage.id), tick \(world.tick), guard \(guarded), \(path)")
                    }
                    hashes.append(world.hash)
                }
                total += limit
                let record = Replay(
                    stage: stage, seed: seed, tuning: world.tuning, commitGuard: guarded,
                    inputs: log, ticks: limit)
                let data = try JSONEncoder().encode(record)
                let copy = try JSONDecoder().decode(Replay.self, from: data)
                try copy.validate(stage: stage)
                XCTAssertEqual(copy.version, 2)
                XCTAssertEqual(copy.stageId, stage.id)
                XCTAssertTrue(hashes == copy.hashes(stage: stage), "Bad replay, stage \(stage.id)")
                if let wrong = stages.first(where: { $0.id != stage.id }) {
                    XCTAssertThrowsError(try copy.validate(stage: wrong))
                }
                let malformed = Replay(
                    stage: stage, seed: seed, tuning: world.tuning, commitGuard: guarded,
                    inputs: [Command(tick: 1, event: .drop(.owl, SeatID(stage.graph.count)))], ticks: limit)
                XCTAssertThrowsError(try malformed.validate(stage: stage))
                var rng = RNG(seed: seed)
                for _ in 0..<(deep ? 8 : 2) {
                    var noisy = data
                    noisy[rng.next(noisy.count)] ^= UInt8(1 + rng.next(255))
                    if Replay.validBytes(Array(noisy)),
                        let decoded = try? JSONDecoder().decode(Replay.self, from: noisy),
                        (try? decoded.validate(stage: stage)) != nil
                    {
                        XCTAssertEqual(decoded.hashes(stage: stage).count, decoded.ticks)
                    }
                }
            }
        }
        print("Audited \(total) campaign transitions with replay and independent scoring")
    }
}
