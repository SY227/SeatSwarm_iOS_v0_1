import XCTest

@testable import SeatCore

extension Audit {
    static func bufferNoConflicts(_ state: State) -> Bool {
        var reserved = Set<SeatID>()
        var busy = Set<Species>()
        for swap in state.swaps {
            let m = swap.move
            guard reserved.insert(m.from).inserted, reserved.insert(m.to).inserted,
                busy.insert(m.mover).inserted
            else { return false }
            if let displaced = m.displaced, !busy.insert(displaced).inserted { return false }
        }
        return true
    }
}

final class ConflictTests: XCTestCase {
    func testLatestDropOwnsSource() throws {
        for flag in flags {
            var state = State(commitGuard: flag)
            let (who, first, second) = try firstPair(state)
            state.advance([.drop(who, first), .drop(who, second)])
            XCTAssertTrue(Audit.bufferNoConflicts(state))
            XCTAssertEqual(state.swaps.map(\.move.to), [second])
            state.waitTicks(maxLatency)
            XCTAssertEqual(state.metrics.committed, 1)
            XCTAssertEqual(state.seating.seat(of: who), second)
        }
    }

    func testIndependentDropsMayShareATick() throws {
        var state = State(commitGuard: false)
        let seated = animals.filter { state.seating.seat(of: $0) != nil }
        XCTAssertGreaterThanOrEqual(seated.count, 4)
        let first = try XCTUnwrap(state.seating.seat(of: seated[1]))
        let second = try XCTUnwrap(state.seating.seat(of: seated[3]))
        state.advance([.drop(seated[0], first), .drop(seated[2], second)])
        XCTAssertEqual(state.swaps.count, 2)
        state.waitTicks(maxLatency)
        XCTAssertEqual(state.metrics.committed, 2)
        XCTAssertEqual(state.seating.seat(of: seated[0]), first)
        XCTAssertEqual(state.seating.seat(of: seated[2]), second)
    }
}

extension ConflictTests {
    func testAppendQueuesRetouchWithoutStealingReservation() throws {
        let t = try Tuning(
            bufferTicks: 9, confirmTicks: 12, cancelTicks: 15, seatGraceTicks: 7, animTicks: 24, append: true)
        var bus = State(tuning: t, commitGuard: false)
        let (who, first, other) = try firstPair(bus)
        bus.advance([.drop(who, first), .drop(who, other)])
        XCTAssertEqual(bus.swaps.map(\.move.to), [first])
        XCTAssertEqual(bus.buffered, [who])
        bus.waitTicks(t.bufferTicks + 1)
        XCTAssertTrue(bus.buffered.isEmpty)
        bus.waitTicks(maxLatency)
        XCTAssertEqual(bus.seating.seat(of: who), first)
        XCTAssertEqual(bus.metrics.committed, 1)
        XCTAssertEqual(bus.metrics.expired, 1)
    }
}
