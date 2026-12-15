import XCTest

@testable import SeatCore

final class PriorityTests: XCTestCase {
    func testPlayerCannotPreemptACommit() throws {
        for flag in flags {
            var state = State(commitGuard: flag)
            let (who, to, other) = try firstPair(state)
            state.advance([.drop(who, to)])
            state.waitTicks(state.tuning.cancelTicks + 1)
            let original = try XCTUnwrap(state.swaps.first)
            XCTAssertTrue(original.committing)
            state.advance([.drop(who, other), .cancel(who), .retarget(who, other)])
            XCTAssertEqual(state.swaps.first?.move, original.move)
            while state.metrics.committed == 0 && state.tick <= maxLatency { state.advance() }
            XCTAssertEqual(state.seating.seat(of: who), to)
            XCTAssertEqual(state.metrics.committed, 1)
        }
    }
}

extension PriorityTests {
    func testUndoAtFirstCommittingTickIsDeferred() throws {
        var bus = State(commitGuard: false)
        let initial = bus.seating
        let (who, to, _) = try firstPair(bus)
        bus.advance([.drop(who, to)])
        bus.waitTicks(max(bus.tuning.confirmTicks, bus.tuning.cancelTicks))
        bus.advance([.undo])
        XCTAssertTrue(try XCTUnwrap(bus.swaps.first).committing)
        bus.waitTicks(maxLatency)
        XCTAssertEqual(bus.metrics.committed, 1)
        XCTAssertEqual(bus.metrics.undos, 1)
        XCTAssertEqual(bus.seating, initial)
    }
}
