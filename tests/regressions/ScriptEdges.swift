import XCTest
@testable import SeatCore

final class ScriptEdgeTests: XCTestCase {
    func testAReservedSeatSurvivesArrivalPreviewAndUndo() throws {
        for flag in flags {
            let leave = try XCTUnwrap(Ride.events.first { $0.change == .dogOff })
            let board = try XCTUnwrap(Ride.events.first { $0.change == .dogOn })
            var state = State(commitGuard: flag)
            let spot = try XCTUnwrap(state.seating.seat(of: .dog))
            state.waitTicks(leave.at)
            XCTAssertEqual(state.seating.location(.dog), .departed)
            XCTAssertTrue(state.seating.locked(spot))
            state.advance([.drop(.bunny, spot), .drop(.dog, SeatID(1))])
            XCTAssertTrue(state.idle)
            XCTAssertEqual(state.metrics.queued, 0)
            let (mover, to, _) = try firstPair(state)
            state.advance([.drop(mover, to)])
            state.waitTicks(maxLatency)
            XCTAssertEqual(state.metrics.committed, 1)
            state.waitTicks(board.at - state.tick - Ride.telegraphTicks)
            XCTAssertEqual(state.seating.location(.dog), .waiting)
            state.advance([.undo])
            XCTAssertEqual(state.seating.location(.dog), .waiting)
            XCTAssertTrue(state.seating.locked(spot))
            state.waitTicks(board.at - state.tick)
            XCTAssertEqual(state.seating.location(.dog), .seated(spot))
            XCTAssertFalse(state.seating.locked(spot))
            let now = state.seating
            state.advance([.undo])
            XCTAssertEqual(state.seating, now)
        }
    }

    func testDepartureWinsAgainstCommitOnSameTick() throws {
        let off = try XCTUnwrap(Ride.events.first { $0.change == .skunkOff })
        var bus = State(commitGuard: false)
        bus.waitTicks(off.at - bus.tuning.animTicks - 1)
        let spot = try XCTUnwrap(bus.seating.seat(of: .skunk))
        let other = try XCTUnwrap(bus.seating.seat(of: .cat))
        bus.advance([.drop(.cat, spot)])
        bus.waitTicks(bus.tuning.animTicks - 1)
        XCTAssertTrue(try XCTUnwrap(bus.swaps.first).committing)
        bus.advance()
        XCTAssertEqual(bus.event, .skunkOff)
        XCTAssertEqual(bus.seating.location(.skunk), .departed)
        XCTAssertTrue(bus.seating.locked(spot))
        XCTAssertNil(bus.seating.occupant(spot))
        XCTAssertEqual(bus.seating.occupant(other), .cat)
        XCTAssertTrue(bus.idle)
        XCTAssertEqual(bus.metrics.committed, 0)
    }

    func testRetouchesCannotStarveTheRoute() throws {
        let change = try XCTUnwrap(Ride.events.first { $0.change == .sunLeft })
        var bus = State(commitGuard: false)
        bus.waitTicks(change.at - 2)
        for i in 0...maxLatency * 2 {
            bus.advance([.drop(.cat, SeatID(i % 2))])
            if bus.event == change.change { break }
        }
        XCTAssertEqual(bus.sun, 0)
    }
}

extension ScriptEdgeTests {
    func testStopRelaxesWindowAndInterruptsCatBeforeCommit() throws {
        let leave = try XCTUnwrap(Ride.events.first { $0.change == .dogOff })
        let board = try XCTUnwrap(Ride.events.first { $0.change == .dogOn })
        var bus = State(commitGuard: false)
        bus.waitTicks(leave.at - 2 * maxLatency)
        let sunlight = try XCTUnwrap(bus.sun)
        let shade = try XCTUnwrap(
            bus.graph.ids.first { bus.graph[$0].side == (sunlight == 0 ? .right : .left) })
        if bus.seating.seat(of: .cat) != shade {
            bus.advance([.drop(.cat, shade)])
            bus.waitTicks(maxLatency)
        }
        XCTAssertEqual(bus.seating.seat(of: .cat), shade)
        XCTAssertFalse(bus.satisfied(.window, for: .cat))
        bus.waitTicks(leave.at - bus.tick - bus.tuning.animTicks - 1)
        bus.advance([.drop(.cat, SeatID(2))])
        bus.waitTicks(bus.tuning.animTicks - 1)
        XCTAssertTrue(try XCTUnwrap(bus.swaps.first).committing)
        bus.advance()
        XCTAssertEqual(bus.event, .dogOff)
        XCTAssertTrue(bus.idle)
        XCTAssertEqual(bus.seating.seat(of: .cat), shade)
        XCTAssertTrue(bus.satisfied(.window, for: .cat))
        bus.waitTicks(board.at - bus.tick - 1)
        XCTAssertEqual(bus.seating.location(.dog), .waiting)
        XCTAssertTrue(bus.satisfied(.window, for: .cat))
        bus.advance()
        XCTAssertEqual(bus.event, .dogOn)
        XCTAssertFalse(bus.satisfied(.window, for: .cat))
    }
}
