import XCTest

@testable import SeatCore

final class InvalidInputTests: XCTestCase {
    func testRejectedWithoutReservation() {
        for flag in flags {
            var state = State(commitGuard: flag)
            let initial = state.seating
            var bad: [InputEvent] = [.outside]
            for who in animals {
                bad += [Int.min, -1, state.graph.count, Int.max].map { .drop(who, SeatID($0)) }
                if let own = state.seating.seat(of: who) {
                    bad.append(.drop(who, own))
                } else {
                    bad += state.graph.ids.map { .drop(who, $0) }
                }
            }
            state.advance(bad)
            XCTAssertTrue(state.idle)
            XCTAssertEqual(state.metrics.queued, 0)
            state.waitTicks(maxLatency)
            XCTAssertEqual(state.seating, initial)
            XCTAssertEqual(state.metrics.committed, 0)
        }
    }
}
