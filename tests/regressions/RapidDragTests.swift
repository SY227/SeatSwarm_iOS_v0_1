import XCTest
@testable import SeatCore

final class RapidDragTests: XCTestCase {
    func testIndependentRapidDragsCannotStealEachOthersPassenger() {
        var s = State()
        s.advance([.drop(.owl, SeatID(5))])
        s.advance()
        s.advance()
        XCTAssertEqual(s.retouch(at: SeatID(0)), .owl)
        XCTAssertEqual(s.retouch(at: SeatID(5)), .owl)
        XCTAssertNil(s.retouch(at: SeatID(2)))
        XCTAssertNil(s.retouch(at: nil))
        s.advance([.drop(.parrot, SeatID(1))])
        XCTAssertEqual(s.swaps.map { $0.move.mover }, [.owl, .parrot])
        XCTAssertEqual(s.retouch(at: SeatID(0)), .owl)
        XCTAssertEqual(s.retouch(at: SeatID(2)), .parrot)
        s.advance([.cancel(.parrot)])
        while s.tick < 17 { s.advance() }
        XCTAssertNil(s.retouch(at: SeatID(5)))
        while s.tick < 30 { s.advance() }
        XCTAssertEqual(s.seating.seat(of: .owl), SeatID(5))
        XCTAssertEqual(s.seating.seat(of: .parrot), SeatID(2))
        XCTAssertTrue(s.happy)
    }
}
