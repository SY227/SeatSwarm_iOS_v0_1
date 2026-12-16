import SeatCore
import SeatFlow
import StageIO
import XCTest

final class DioramaJourneyTests: XCTestCase {
    func testPartialCataloguesRemainPlayable() throws {
        let all = try StageCatalog.load()
        for stages in [Array(all.prefix(12)), Array(all.prefix(47)), all.filter({ $0.id != 9 })] {
            var route = Journey(validatedStages: stages)
            XCTAssertTrue(route.send(.skip))
            for stage in stages {
                if case .transition = route.screen { XCTAssertTrue(route.send(.skip)) }
                XCTAssertEqual(route.screen, .stage(stage.id))
                XCTAssertTrue(route.send(.finish(happyTicks: 0, elapsed: stage.duration, swaps: 0)))
            }
            XCTAssertEqual(route.completed, stages.count)
            let saved = try route.encoded()
            let recovered = Journey.load(saved, validatedStages: all)
            XCTAssertEqual(recovered.completed, stages.count)
            if stages.last?.id == 48 {
                XCTAssertEqual(recovered.current, 9)
                XCTAssertEqual(recovered.lanterns(for: 9), 0)
                XCTAssertEqual(recovered.lanterns(for: 10), 1)
                XCTAssertTrue(recovered.unlocked(48))
            }
        }
    }

    // INV-35. Replays do not chain, even at a crossing or the final stop.
    func testReplaysReturnToMap() throws {
        let stages = try StageCatalog.load()
        var route = Journey(validatedStages: stages)
        XCTAssertTrue(route.send(.elapsed))
        for stage in stages {
            if case .transition = route.screen { XCTAssertTrue(route.send(.elapsed)) }
            XCTAssertTrue(route.send(.finish(happyTicks: stage.duration, elapsed: stage.duration, swaps: 1)))
        }
        XCTAssertTrue(route.send(.skip))
        XCTAssertTrue(route.send(.journey))
        let original = try route.encoded()
        for stage in stages {
            XCTAssertTrue(route.send(.play(stage.id)))
            XCTAssertTrue(route.send(.finish(happyTicks: 0, elapsed: stage.duration, swaps: 0)))
            XCTAssertEqual(route.screen, .map)
            XCTAssertEqual(try route.encoded(), original)
        }
    }

    func testLanternCutoffAndReplayEnding() throws {
        let stages = try StageCatalog.load()
        for bonus in 3...5 {
            var journey = Journey(validatedStages: stages)
            XCTAssertTrue(journey.send(.elapsed))
            for stage in stages {
                if case .transition = journey.screen { XCTAssertTrue(journey.send(.skip)) }
                let moves = stage.lanterns.moves + (stage.id <= bonus ? 2 : 3)
                XCTAssertTrue(journey.send(.finish(happyTicks: 100, elapsed: 100, swaps: moves)))
            }
            XCTAssertEqual(journey.totalLanterns, 96 + bonus)
            XCTAssertEqual(journey.screen, .ending(bonus >= 4 ? .lanternNight : .quietRideHome))
            if bonus == 3 {
                XCTAssertTrue(journey.send(.showMap))
                XCTAssertTrue(journey.send(.play(4)))
                XCTAssertTrue(journey.send(.finish(happyTicks: 100, elapsed: 100, swaps: 1)))
                XCTAssertEqual(journey.screen, .map)
                XCTAssertEqual(journey.totalLanterns, 100)
                XCTAssertTrue(journey.send(.watchEnding))
                XCTAssertEqual(journey.screen, .ending(.lanternNight))
            }
        }
    }

    func testLanternBandsAndPauseOptions() throws {
        let stages = try StageCatalog.load()
        let first = try XCTUnwrap(stages.first)
        let band = first.lanterns
        var journey = Journey(validatedStages: stages)
        XCTAssertTrue(journey.send(.skip))
        let before = try journey.encoded()
        for bad in [
            FlowEvent.finish(happyTicks: 0, elapsed: 0, swaps: 1),
            .finish(happyTicks: 101, elapsed: 100, swaps: 0),
            .finish(happyTicks: 1, elapsed: Int.max, swaps: 1),
            .finish(happyTicks: 9, elapsed: 10, swaps: -1),
        ] {
            XCTAssertFalse(journey.send(bad))
            XCTAssertEqual(try journey.encoded(), before)
        }
        var options = journey.preferences
        options.hints = false
        options.relax = true
        XCTAssertTrue(journey.send(.change(options)))
        let restored = Journey.load(try journey.encoded(), validatedStages: stages)
        XCTAssertEqual(restored.preferences, options)
        XCTAssertTrue(restored.hasSave)
        for (happy, award) in [(band.silver - 1, 1), (band.silver, 2), (band.gold - 1, 2), (band.gold, 3)] {
            var run = journey
            XCTAssertTrue(run.send(.finish(happyTicks: happy, elapsed: 100, swaps: band.moves + 2)))
            XCTAssertEqual(run.lastAward, award)
            XCTAssertEqual(run.totalLanterns, award)
        }
    }

    func testLegacySaveKeepsUnlockedStages() throws {
        let stages = try StageCatalog.load()
        var original = Journey(stages: stages)
        for event in [FlowEvent.elapsed, .journey, .play(1), .complete(happyTicks: 71)] {
            XCTAssertTrue(original.send(event))
        }
        var migrated = Journey.load(try original.encoded(), validatedStages: stages)
        XCTAssertEqual(migrated.completed, 1)
        XCTAssertEqual(migrated.lanterns(for: 1), 1)
        XCTAssertTrue(migrated.send(.skip))
        XCTAssertTrue(migrated.send(.play(1)))
        XCTAssertEqual(migrated.screen, .stage(1))
        XCTAssertEqual(migrated.current, 2)
    }
}
