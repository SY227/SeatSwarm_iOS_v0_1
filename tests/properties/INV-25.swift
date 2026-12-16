import StageIO
import XCTest
@testable import SeatCore

final class StageProgressTests: XCTestCase {
    /// Sample reachable settled arrangements without assuming the player
    /// always follows the solution. The bot harness probes further traces.
    func testSettledStageProgress() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, StageFixtures.expectedCount)
        var checked = 0
        for stage in stages {
            for flag in flags {
                var random = RNG(seed: UInt64(stage.id) &* 7_919)
                var world = State(stage: stage, commitGuard: flag)
                let ticks = StageFixtures.boundaries(stage) + [stage.duration]
                for (time, deadline) in zip(ticks, ticks.dropFirst()) {
                    world.waitTicks(time - world.tick)
                    let attempts = min(deep ? 12 : 3, (deadline - time - 1) / (maxLatency + 1))
                    for _ in 0..<attempts {
                        let label = "Stage \(stage.id), guard \(flag), tick \(world.tick)"
                        XCTAssertTrue(world.idle, label)
                        let choices = stage.cast.flatMap { rider in
                            candidates(world, moving: rider).map { InputEvent.drop(rider, $0) }
                        }
                        guard !choices.isEmpty else { return XCTFail("No legal action. " + label) }
                        if !world.happy {
                            let route = try XCTUnwrap(Solver.path(world, depth: 3, happy: false), label)
                            XCTAssertLessThanOrEqual(route.count, 3, label)
                            var improved = world
                            for move in route {
                                improved = try XCTUnwrap(improved.projected(move.mover, to: move.to), label)
                            }
                            XCTAssertGreaterThan(improved.score, world.score, label)
                            checked += 1
                        }
                        let count = world.metrics.committed
                        world.advance([choices[random.next(choices.count)]])
                        world.waitTicks(maxLatency)
                        XCTAssertEqual(world.metrics.committed, count + 1, label)
                    }
                }
            }
        }
        XCTAssertGreaterThan(checked, 0)
        print("Proved improving paths for \(checked) sampled unhappy arrangements")
    }
}
