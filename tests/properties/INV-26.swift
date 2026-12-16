import SeatFlow
import StageIO
import XCTest

final class ProgressionTests: XCTestCase {
    func testLinearUnlocks() throws {
        let stages = try StageCatalog.load()
        var journey = Journey(stages: stages)
        XCTAssertFalse(journey.hasSave)
        XCTAssertEqual(journey.current, 1)
        XCTAssertEqual(journey.completed, 0)
        XCTAssertTrue(journey.send(.skip))
        XCTAssertFalse(journey.send(.resume))
        XCTAssertTrue(journey.send(.journey))
        for invalid in [Int.min, -1, 0, stages.count + 1, Int.max] {
            XCTAssertFalse(journey.unlocked(invalid))
            XCTAssertFalse(journey.send(.play(invalid)))
        }

        for stage in stages {
            let id = stage.id
            XCTAssertEqual(journey.current, id)
            XCTAssertEqual(journey.completed, id - 1)
            XCTAssertEqual(journey.screen, .map)
            for other in stages {
                XCTAssertEqual(journey.unlocked(other.id), other.id <= id)
                if other.id > id { XCTAssertFalse(journey.send(.play(other.id))) }
            }
            XCTAssertTrue(journey.send(.play(id)))
            XCTAssertTrue(journey.hasSave)
            XCTAssertEqual(journey.screen, .stage(id))
            XCTAssertFalse(journey.send(.complete(happyTicks: stage.duration + 1)))
            XCTAssertEqual(journey.completed, id - 1)
            XCTAssertTrue(journey.send(.complete(happyTicks: 0)))
            XCTAssertEqual(journey.completed, id)
            XCTAssertEqual(journey.current, min(id + 1, stages.count))
            if id == stages.count { break }
            if case .transition = journey.screen { XCTAssertTrue(journey.send(.skip)) }
            XCTAssertEqual(journey.screen, .stage(id + 1))
            XCTAssertTrue(journey.send(.back))
        }

        // Prior stages remain replayable. Neither replaying nor backing out
        // may move the Continue destination backwards.
        XCTAssertTrue(journey.send(.back))
        XCTAssertTrue(journey.send(.journey))
        XCTAssertTrue(journey.send(.play(1)))
        XCTAssertTrue(journey.send(.complete(happyTicks: 1)))
        XCTAssertEqual(journey.completed, stages.count)
        XCTAssertEqual(journey.current, stages.count)
        XCTAssertTrue(journey.send(.back))
        XCTAssertTrue(journey.send(.back))
        XCTAssertTrue(journey.send(.resume))
        XCTAssertEqual(journey.screen, .stage(stages.count))
    }

    func testMissingOrMisorderedStagesCannotFinish() throws {
        let stages = try StageCatalog.load()
        for invalid in [[], Array(stages.dropLast()), Array(stages.reversed()), Array(stages.dropFirst())] {
            var journey = Journey(stages: invalid)
            XCTAssertTrue(journey.send(.elapsed))
            XCTAssertTrue(journey.send(.journey))
            XCTAssertFalse(journey.send(.play(1)))
            XCTAssertFalse(journey.send(.complete(happyTicks: 0)))
            XCTAssertEqual(journey.completed, 0)
            XCTAssertEqual(journey.screen, .map)
        }
    }
}
