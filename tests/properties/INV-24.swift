import StageIO
import XCTest
@testable import SeatCore

final class StageSolutionTests: XCTestCase {
    /// Execute the solver decisions through live input, including the animation,
    /// retries, and guards. No projection here can count as a landed swap.
    func testScriptedStageSolutions() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, StageFixtures.expectedCount)
        for flag in flags {
            var total = 0
            for stage in stages {
                var world = State(stage: stage, commitGuard: flag)
                let ticks = StageFixtures.boundaries(stage) + [stage.duration]
                for (change, deadline) in zip(ticks, ticks.dropFirst()) {
                    let label = "Stage \(stage.id), tick \(change), guard \(flag)"
                    guard world.tick <= change else { return XCTFail("Missed " + label) }
                    world.waitTicks(change - world.tick)
                    XCTAssertTrue(world.idle, label)
                    if change != 0 { XCTAssertTrue(world.disruption, label) }
                    let solution = try XCTUnwrap(Solver.path(world, depth: 4), label)
                    for move in solution {
                        guard world.tick + maxLatency + 1 < deadline else {
                            return XCTFail("No time to finish " + label)
                        }
                        let count = world.metrics.committed
                        world.advance([.drop(move.mover, move.to)])
                        world.waitTicks(maxLatency)
                        XCTAssertEqual(world.metrics.committed, count + 1, label)
                        XCTAssertTrue(world.idle, label)
                    }
                    XCTAssertTrue(world.happy && Reference(world).happy, label)
                    XCTAssertLessThan(world.tick, deadline, label)
                    total += 1
                }
            }
            print("Completed \(total) timed solution windows across \(stages.count) stages, guard=\(flag)")
        }
    }
}
