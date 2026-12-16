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
