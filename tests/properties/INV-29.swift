import SeatFlow
import StageIO
import XCTest

final class EndingTests: XCTestCase {
    func testEndingThreshold() throws {
        let stages = try StageCatalog.load()
        let possible = stages.reduce(0) { $0 + $1.duration }
        let cutoff = (possible * 70 + 99) / 100

        func finish(_ ticks: Int, threshold: Int = 70, lastFirst: Bool = false) throws -> Journey {
            var journey = Journey(stages: stages, threshold: threshold)
            var remaining = ticks
            journey.send(.skip)
            journey.send(.journey)
            journey.send(.play(1))
            var credits = stages.map { stage -> Int in
                let used = min(stage.duration, remaining)
                remaining -= used
                return used
            }
            if lastFirst {
                // Allocate the same total to the opposite end of the journey.
                remaining = ticks
                credits = stages.reversed().map { stage in
                    let used = min(stage.duration, remaining)
                    remaining -= used
                    return used
                }.reversed()
            }
            for (stage, happy) in zip(stages, credits) {
                XCTAssertEqual(journey.screen, .stage(stage.id))
                XCTAssertTrue(journey.send(.complete(happyTicks: happy)))
                if case .transition = journey.screen { journey.send(.elapsed) }
            }
            return journey
        }

        for offset in -1...1 {
            let forward = try finish(cutoff + offset)
            let reverse = try finish(cutoff + offset, lastFirst: true)
            XCTAssertEqual(forward.screen, reverse.screen)
            XCTAssertEqual(forward.screen, offset < 0 ? .ending(.quietRideHome) : .ending(.lanternNight))
        }
        XCTAssertEqual(try finish(0, threshold: 0).screen, .ending(.lanternNight))
        XCTAssertEqual(try finish(possible, threshold: 100).screen, .ending(.lanternNight))
        XCTAssertEqual(try finish(possible - 1, threshold: 100).screen, .ending(.quietRideHome))

        var finished = try finish(possible, threshold: 100)
        let prior = try finished.encoded()
        XCTAssertTrue(finished.send(.skip))
        XCTAssertTrue(finished.send(.resume))
        XCTAssertTrue(finished.send(.complete(happyTicks: 0)))
        XCTAssertEqual(finished.screen, .ending(.lanternNight))
        XCTAssertEqual(try finished.encoded(), prior)
    }
}
