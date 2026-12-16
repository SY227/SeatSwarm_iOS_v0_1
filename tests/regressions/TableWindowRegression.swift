import StageIO
import XCTest
@testable import SeatCore

final class TableWindowRegression: XCTestCase {
    /// The original café opener allowed an owl/parrot exchange that left
    /// the unhappy cat without an improving path through the commit guard.
    func testFirstCafeExchangeStillAllowsRecovery() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.venue == .cafe })
        var room = State(stage: stage)
        let target = try XCTUnwrap(room.seating.seat(of: .parrot))
        room.advance([.drop(.owl, target)])
        room.waitTicks(maxLatency)
        XCTAssertEqual(room.metrics.committed, 1)
        XCTAssertEqual(room.seating.occupant(target), .owl)
        if room.happy { return }
        let route = try XCTUnwrap(Solver.path(room, depth: 3, happy: false))
        let previous = room.score
        for move in route {
            room.advance([.drop(move.mover, move.to)])
            room.waitTicks(maxLatency)
        }
        XCTAssertGreaterThan(room.score, previous)
    }
}
