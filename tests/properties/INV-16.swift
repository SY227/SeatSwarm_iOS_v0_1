import XCTest

@testable import SeatCore

final class UndoTests: XCTestCase {
    func testUndoRestoresEveryLegalOpeningMove() {
        for flag in flags {
            let base = State(commitGuard: flag)
            var count = 0
            for who in animals {
                for to in candidates(base, moving: who) {
                    var state = base
                    state.advance([.drop(who, to)])
                    state.waitTicks(maxLatency)
                    XCTAssertEqual(state.metrics.committed, 1)
                    state.advance([.undo])
                    XCTAssertEqual(state.seating, base.seating)
                    XCTAssertEqual(state.moods, base.moods)
                    XCTAssertEqual(state.happy, base.happy)
                    XCTAssertEqual(state.metrics.undos, 1)
                    state.advance([.undo])
                    XCTAssertEqual(state.metrics.undos, 1)
                    count += 1
                }
            }
            XCTAssertGreaterThan(count, 0)
        }
    }
}
