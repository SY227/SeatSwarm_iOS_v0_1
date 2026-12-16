import StageIO
import XCTest
@testable import SeatCore

final class SceneryTelegraphTests: XCTestCase {
    func testSceneryTelegraphs() throws {
        var count = 0
        for stage in try StageCatalog.load() {
            var world = State(stage: stage)
            for next in stage.timeline.dropFirst() {
                let start = next.at - Ride.telegraphTicks
                guard start >= world.tick else { return XCTFail("Overlapping cues at stage \(stage.id)") }
                if world.tick < start {
                    world.waitTicks(start - world.tick - 1)
                    XCTAssertNil(world.upcoming)
                    world.advance()
                }
                let previous = world.exterior
                for _ in 0..<Ride.telegraphTicks {
                    guard world.upcoming == next, world.exterior == previous else {
                        return XCTFail("Wrong scenery cue in stage \(stage.id) at tick \(world.tick)")
                    }
                    world.advance()
                }
                XCTAssertEqual(world.tick, next.at)
                XCTAssertEqual(world.exterior, next)
                XCTAssertTrue(world.disruption)
                count += 1
            }
        }
        XCTAssertGreaterThan(count, 0)
        print("Checked \(count) scenery cues for \(Ride.telegraphTicks) ticks each")
    }
}
