import XCTest
@testable import SeatCore

final class RapidDragTests: XCTestCase {
    func testIndependentRapidDragsCannotStealEachOthersPassenger() throws {
        var s = State()
        let owl = try XCTUnwrap(s.seating.seat(of: .owl))
        let child = try XCTUnwrap(s.seating.seat(of: .duckling))
        let parent = try XCTUnwrap(s.seating.seat(of: .parentDuck))
        let bird = try XCTUnwrap(s.seating.seat(of: .parrot))
        s.advance([.drop(.owl, child)])
        s.advance()
        s.advance()
        XCTAssertEqual(s.retouch(at: owl), .owl)
        XCTAssertEqual(s.retouch(at: child), .owl)
        XCTAssertNil(s.retouch(at: bird))
        XCTAssertNil(s.retouch(at: nil))
        s.advance([.drop(.parrot, parent)])
        XCTAssertEqual(s.swaps.map { $0.move.mover }, [.owl, .parrot])
        XCTAssertEqual(s.retouch(at: owl), .owl)
        XCTAssertEqual(s.retouch(at: bird), .parrot)
        s.advance([.cancel(.parrot)])
        while s.tick < 17 { s.advance() }
        XCTAssertNil(s.retouch(at: child))
        while s.tick < 30 { s.advance() }
        XCTAssertEqual(s.seating.seat(of: .owl), child)
        XCTAssertEqual(s.seating.seat(of: .parrot), bird)
        XCTAssertTrue(s.happy)
    }
}
