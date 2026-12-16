import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class Lantern6Tests: XCTestCase {
    func testINV84HumanTiming() throws {
        let all = try StageCatalog.load()
        let second = all[1]
        XCTAssertGreaterThanOrEqual(second.duration, 60 * Ride.hz)
        let bar = try XCTUnwrap(second.lanterns.bar)
        XCTAssertEqual(bar.award(firstHappy: nil), 1)
        XCTAssertEqual(bar.award(firstHappy: bar.gold.ticks), 3)
        XCTAssertEqual(bar.award(firstHappy: bar.gold.ticks + 1), 2)
        XCTAssertEqual(bar.award(firstHappy: bar.silver.ticks), 2)
        XCTAssertEqual(bar.award(firstHappy: bar.silver.ticks + 1), 1)
        XCTAssertGreaterThanOrEqual(bar.silver.ticks, 20 * Ride.hz)
        XCTAssertTrue(second.lanterns.source?.hasPrefix("human-persona@") == true)
        var journey = Journey(validatedStages: all)
        XCTAssertTrue(journey.send(.skip))
        XCTAssertTrue(journey.send(.finish(happyTicks: 0, elapsed: all[0].duration, swaps: 0)))
        // The old second stop awarded bronze to a family who solved it at 20s.
        journey.recordFirstHappy(20 * Ride.hz)
        XCTAssertTrue(journey.send(.finish(happyTicks: 300, elapsed: 1500, swaps: 3)))
        XCTAssertGreaterThanOrEqual(journey.lastAward, 2)
        XCTAssertTrue(journey.send(.finish(happyTicks: 0, elapsed: all[2].duration, swaps: 0)))
        XCTAssertEqual(journey.lastAward, 1)
    }

    func testHumanStopTwoReplay() throws {
        let second = try StageCatalog.load()[1]
        let url = URL(fileURLWithPath: "replays/seeds/stop-2-human.json")
        let trace = try JSONDecoder().decode(Replay.self, from: Data(contentsOf: url))
        var rules = RideRules()
        var first: Int?
        let room = try trace.reconstructed(stage: second) { state in
            if !state.lastCommits.isEmpty && first == nil { first = state.tick }
            rules.observe(state)
        }
        XCTAssertEqual(first, 15 * Ride.hz)
        XCTAssertEqual(rules.firstHappyTick, 20 * Ride.hz)
        XCTAssertTrue(rules.finished(room))
        var journey = Journey(validatedStages: [second])
        XCTAssertTrue(journey.send(.skip))
        journey.recordFirstHappy(rules.firstHappyTick)
        let result = FlowEvent.finish(
            happyTicks: room.metrics.happyTicks, elapsed: room.tick, swaps: room.metrics.committed)
        XCTAssertTrue(journey.send(result))
        XCTAssertEqual(journey.lastAward, 2)
    }

    func testFirstHappyIsStableThroughSaveAndUndo() throws {
        let stop = try StageCatalog.load()[0]
        var room = State(stage: stop)
        var rules = RideRules()
        let seat = try XCTUnwrap(room.seating.seat(of: .owl))
        let drop = InputEvent.drop(.duckling, seat)
        for i in 0..<90 {
            room.advance(i == 0 ? [drop] : [])
            rules.observe(room)
            if !room.happy { XCTAssertNil(rules.firstHappyTick) }
        }
        let first = try XCTUnwrap(rules.firstHappyTick)
        XCTAssertEqual(first, room.tick - room.metrics.happyTicks + 1)
        let trace = Replay(
            stage: stop, seed: room.seed, tuning: room.tuning, commitGuard: room.commitGuard,
            inputs: [Command(tick: 1, event: drop)], ticks: room.tick)
        let bytes = try RideSnapshot.capture(room, trace: trace, pending: [])
        var restored = try RideSnapshot.decode(bytes).restore(stage: stop)
        XCTAssertEqual(restored.rules.firstHappyTick, first)
        var commands = restored.commands
        let before = try XCTUnwrap(restored.history.rewind(commands: &commands))
        XCTAssertNil(before.1.firstHappyTick)
        XCTAssertTrue(commands.isEmpty)
    }

    func testINV89EveryScreenHasBack() throws {
        let all = try StageCatalog.load()
        var route = Journey(validatedStages: all)
        func check(_ next: AppScreen) throws {
            var copy = route
            let saved = try route.encoded()
            XCTAssertTrue(copy.send(.back))
            XCTAssertEqual(copy.screen, next)
            XCTAssertEqual(try copy.encoded(), saved)
        }
        try check(.menu)
        XCTAssertTrue(route.send(.back))
        try check(.menu)
        XCTAssertTrue(route.send(.settings))
        try check(.menu)
        XCTAssertTrue(route.send(.back))
        XCTAssertTrue(route.send(.journey))
        try check(.menu)
        XCTAssertTrue(route.send(.play(1)))
        for stage in all {
            if case .transition(let id) = route.screen {
                try check(.map)
                XCTAssertTrue(route.send(.skip))
                XCTAssertEqual(route.screen, .stage(id))
            }
            try check(.map)
            XCTAssertTrue(route.send(.finish(happyTicks: 0, elapsed: stage.duration, swaps: 0)))
        }
        try check(.menu)
    }
}
