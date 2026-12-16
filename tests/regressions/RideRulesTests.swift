import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class RideRulesTests: XCTestCase {
    /// Keep a genuine bus layout and two scenery phases. The sheltered
    /// control makes every seat comfortable independent of the scenery.
    private func bus(control: Bool) throws -> StageDefinition {
        let file = StageFixtures.root.appendingPathComponent("content/stages/bus/02.json")
        var data = try StageFixtures.object(Data(contentsOf: file))
        let phases = try XCTUnwrap(data["timeline"] as? [[String: Any]])
        var last = try XCTUnwrap(phases.last)
        last["at"] = Ride.hz * 45
        data["duration"] = Ride.hz * 120
        data["timeline"] = [phases[0], last]
        data["events"] = []
        if control {
            data["rules"] = Species.allCases.map { _ in ["sheltered!"] }
            data.removeValue(forKey: "today")
        }
        return try StageCatalog.decode(StageFixtures.bytes(data))
    }

    /// INV-39. Neither a happy opening nor a momentary recovery may complete
    /// a normal ride until the final wave has actually been applied.
    func testSettleAfterFinalWaveAndFastForwardEquivalence() throws {
        let stage = try bus(control: true)
        var room = State(stage: stage)
        var rules = RideRules()
        let boundary = try XCTUnwrap(RideRules.nextWaveTick(room))
        XCTAssertEqual(boundary, stage.lastWaveTick)
        XCTAssertTrue(RideRules.allContent(room))
        var ordinary = room
        ordinary.waitTicks(boundary)
        while RideRules.canFastForward(room) {
            for _ in 0..<3 {
                guard RideRules.canFastForward(room) else { break }
                room.advance()
                rules.observe(room)
                XCTAssertFalse(rules.finished(room))
            }
        }
        XCTAssertEqual(room.tick, boundary)
        XCTAssertEqual(room.hash, ordinary.hash)
        XCTAssertNil(RideRules.nextWaveTick(room))
        for _ in 1..<(Ride.hz * 5) {
            XCTAssertFalse(rules.finished(room))
            room.advance()
            rules.observe(room)
        }
        XCTAssertTrue(rules.finished(room))
        XCTAssertFalse(room.ended)
        XCTAssertFalse(RideRules.canFastForward(room))
        var idle = State(stage: try bus(control: false))
        XCTAssertFalse(RideRules.canFastForward(idle))
        idle.waitTicks(idle.stage.duration)
        XCTAssertTrue(RideRules().finished(idle))
    }

    func testTutorialPawAndFourSecondSettle() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.isTutorial })
        var room = State(stage: stage)
        var rules = RideRules()
        let delay = 5 * Ride.hz / 2
        for _ in 1..<delay {
            room.advance()
            rules.observe(room)
        }
        XCTAssertNil(rules.hint(room, idle: room.tick, enabled: true))
        room.advance()
        rules.observe(room)
        let hint = try XCTUnwrap(rules.hint(room, idle: room.tick, enabled: true))
        XCTAssertEqual(hint.level, .trail)
        XCTAssertEqual(hint.rider, .duckling)
        let target = try XCTUnwrap(hint.target)
        XCTAssertEqual(room.seating.occupant(target), .owl)
        let command = Command(tick: room.tick + 1, event: .drop(hint.rider, target))
        room.advance([command.event])
        rules.observe(room)
        for _ in 0..<room.tuning.animTicks {
            room.advance()
            rules.observe(room)
        }
        XCTAssertTrue(RideRules.allContent(room))
        XCTAssertFalse(RideRules.canFastForward(room))
        for _ in 1..<(4 * Ride.hz) {
            XCTAssertFalse(rules.finished(room))
            room.advance()
            rules.observe(room)
        }
        XCTAssertTrue(rules.finished(room))
        XCTAssertEqual(room.metrics.committed, 1)
        let replay = Replay(
            stage: stage, seed: room.seed, tuning: room.tuning, commitGuard: room.commitGuard,
            inputs: [command], ticks: room.tick)
        XCTAssertTrue(try RideRules.wasSettled(replay, stage: stage))
    }

    /// INV-43. Exercise the edge ticks using an idle bot. Compare the room
    /// with a second run that never asks for a recommendation.
    func testHintLadderIsOptionalAndCannotDispatch() throws {
        var room = State(stage: try bus(control: false))
        var plain = room
        var rules = RideRules()
        XCTAssertFalse(room.happy)
        let cuts: [(Int, RideHint.Level)] = [(8, .cause), (16, .trail), (30, .ghost)]
        var previous: RideHint.Level?
        for (seconds, level) in cuts {
            while room.tick < seconds * Ride.hz - 1 {
                room.advance()
                rules.observe(room)
            }
            XCTAssertEqual(rules.hint(room, idle: room.tick, enabled: true)?.level, previous)
            room.advance()
            rules.observe(room)
            let hint = try XCTUnwrap(rules.hint(room, idle: room.tick, enabled: true))
            XCTAssertEqual(hint.level, level)
            if level != .cause {
                let seat = try XCTUnwrap(hint.target)
                XCTAssertTrue(room.canMove(hint.rider, to: seat))
            }
            XCTAssertNil(rules.hint(room, idle: 0, enabled: true))
            XCTAssertNil(rules.hint(room, idle: room.tick, enabled: false, requested: true))
            XCTAssertEqual(rules.hint(room, idle: 0, enabled: true, requested: true)?.level, .ghost)
            previous = level
        }
        plain.waitTicks(room.tick)
        XCTAssertEqual(room.hash, plain.hash)
        XCTAssertEqual(room.metrics.committed, 0)
    }
}
