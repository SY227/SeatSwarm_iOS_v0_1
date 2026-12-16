import XCTest

@testable import SeatCore

final class BufferTests: XCTestCase {
    func testBusyDropExpiresAndNeverResurrects() throws {
        let tuning = try Tuning(
            bufferTicks: 3, confirmTicks: 12, cancelTicks: 15,
            seatGraceTicks: 2, animTicks: 24)
        var state = State(tuning: tuning, commitGuard: false)
        let seated = animals.filter { state.seating.seat(of: $0) != nil }
        let target = try XCTUnwrap(state.seating.seat(of: seated[1]))
        state.advance([.drop(seated[0], target)])
        state.waitTicks(tuning.cancelTicks + 1)
        XCTAssertTrue(try XCTUnwrap(state.swaps.first).committing)
        state.advance([.drop(seated[2], target)])
        XCTAssertEqual(state.buffered, [seated[2]])
        state.waitTicks(tuning.bufferTicks - 1)
        XCTAssertEqual(state.buffered, [seated[2]])
        state.waitTicks(2)
        XCTAssertTrue(state.buffered.isEmpty)
        state.waitTicks(2 * maxLatency)
        XCTAssertEqual(state.metrics.expired, 1)
        XCTAssertEqual(state.metrics.committed, 1)
        XCTAssertEqual(state.seating.occupant(target), seated[0])
    }

    func testRetryAfterBusySeatFrees() throws {
        var state = State(commitGuard: false)
        let seated = animals.filter { state.seating.seat(of: $0) != nil }
        let target = try XCTUnwrap(state.seating.seat(of: seated[1]))
        let from = try XCTUnwrap(state.seating.seat(of: seated[0]))
        state.advance([.drop(seated[0], target)])
        var probe = state
        while probe.metrics.committed == 0 && probe.tick < maxLatency + 1 { probe.advance() }
        XCTAssertEqual(probe.metrics.committed, 1)
        state.waitTicks(probe.tick - state.tick - 2)
        state.advance([.drop(seated[2], from)])
        XCTAssertEqual(state.buffered, [seated[2]])
        state.waitTicks(maxLatency)
        XCTAssertTrue(state.idle)
        XCTAssertEqual(state.seating.occupant(from), seated[2])
        XCTAssertEqual(state.metrics.committed, 2)
        XCTAssertLessThanOrEqual(state.metrics.maxLatency, maxLatency)
    }
}

extension BufferTests {
    func testBusyRetryWindowIncludesTheLastTick() throws {
        let tuning = try Tuning(
            bufferTicks: 3, confirmTicks: 12, cancelTicks: 15,
            seatGraceTicks: 2, animTicks: 24)
        for offset in -1...1 {
            var bus = State(tuning: tuning, commitGuard: false)
            let target = try XCTUnwrap(bus.seating.seat(of: .owl))
            bus.advance([.drop(.cat, target)])
            let hold = tuning.bufferTicks + offset
            bus.waitTicks(tuning.animTicks - hold - 1)
            bus.advance([.drop(.parrot, target)])
            XCTAssertEqual(bus.buffered, [.parrot])
            bus.waitTicks(maxLatency)
            XCTAssertEqual(bus.metrics.expired, offset > 0 ? 1 : 0)
            XCTAssertEqual(bus.metrics.committed, offset > 0 ? 1 : 2)
            XCTAssertEqual(bus.seating.occupant(target), offset > 0 ? .cat : .parrot)
            XCTAssertTrue(bus.idle)
        }
    }
    func testFreshlyOccupiedAndFreedSeatGrace() throws {
        for offset in -1...1 {
            var bus = State(commitGuard: false)
            let take = try XCTUnwrap(bus.graph.ids.first { bus.seating.occupant($0) == nil })
            let vacate = try XCTUnwrap(bus.seating.seat(of: .cat))
            bus.advance([.drop(.cat, take)])
            bus.waitTicks(bus.tuning.animTicks + bus.tuning.seatGraceTicks + offset - 1)
            bus.advance([.drop(.owl, take), .drop(.parrot, vacate)])
            XCTAssertEqual(bus.buffered, offset <= 0 ? [.owl] : [])
            XCTAssertTrue(bus.swaps.contains { $0.move.mover == .parrot })
            bus.waitTicks(maxLatency)
            XCTAssertEqual(bus.seating.occupant(take), .owl)
            XCTAssertEqual(bus.seating.occupant(vacate), .parrot)
            XCTAssertTrue(bus.idle)
        }
    }
}
