import XCTest

@testable import SeatCore

final class RecoveryTests: XCTestCase {
    /// Follow actual input and commit timing, including guard revalidation.
    /// At every arrival, departure or environmental change, verify the next
    /// route back to a content cabin. This samples the scripted route and
    /// does not claim exhaustive reachability over all possible permutations.
    func testScriptedRecovery() throws {
        for flag in flags {
            for seed: UInt64 in [227, 0, 1, .max] {
                var bus = State(seed: seed, commitGuard: flag)
                for when in [0] + Ride.events.map(\.at) {
                    bus.waitTicks(when - bus.tick)
                    if bus.happy { continue }
                    let context = "Seed \(seed), guard \(flag), tick \(when)"
                    let improvement = try XCTUnwrap(Solver.path(bus, happy: false), context)
                    XCTAssertLessThanOrEqual(improvement.count, 3)
                    var probe = bus
                    for step in improvement {
                        probe = try XCTUnwrap(probe.projected(step.mover, to: step.to), context)
                    }
                    XCTAssertGreaterThan(probe.score, bus.score, context)
                    let solution = try XCTUnwrap(Solver.path(bus), context)
                    XCTAssertLessThanOrEqual(solution.count, 3, context)
                    for step in solution {
                        let count = bus.metrics.committed
                        bus.advance([.drop(step.mover, step.to)])
                        bus.waitTicks(maxLatency)
                        XCTAssertEqual(bus.metrics.committed, count + 1, context)
                        XCTAssertTrue(bus.idle, context)
                    }
                    XCTAssertTrue(bus.happy, context)
                }
            }
        }
    }
}
