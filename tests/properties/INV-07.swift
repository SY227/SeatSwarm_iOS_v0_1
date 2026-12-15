import XCTest

@testable import SeatCore

final class CancellationTests: XCTestCase {
    func testCancelLeavesNoDelayedCommit() {
        for flag in flags {
            let base = State(commitGuard: flag)
            var exercised = 0
            for who in animals {
                for to in candidates(base, moving: who) {
                    var state = base
                    state.advance([.drop(who, to)])
                    state.advance([.cancel(who)])
                    state.waitTicks(maxLatency)
                    XCTAssertEqual(state.seating, base.seating)
                    XCTAssertEqual(state.metrics.committed, 0)
                    XCTAssertEqual(state.metrics.cancelled, 1)
                    XCTAssertTrue(state.idle)
                    exercised += 1
                }
            }
            XCTAssertGreaterThan(exercised, 0)
        }
    }
}
