import Dispatch
import SeatCore
import SeatFlow
import StageIO
import XCTest

/// Compare the old synchronous call to the new presentation path at the
/// first concert idle threshold. Timings are diagnostic, not frame samples.
final class HintFrameTests: XCTestCase {
    func testINV68ConcertSearchIsDeferred() throws {
        let stages = try StageCatalog.load()
        let last = try XCTUnwrap(stages.last)
        XCTAssertEqual(last.venue, .concert)
        var room = State(stage: last)
        var rules = RideRules()
        for _ in 0..<(16 * Ride.hz) {
            room.advance([])
            rules.observe(room)
        }
        let hash = room.hash
        var reference = rules
        let start = DispatchTime.now().uptimeNanoseconds
        let cause = rules.hint(room, idle: room.tick, enabled: true, deferSearch: true)
        let split = DispatchTime.now().uptimeNanoseconds
        let expected = reference.hint(room, idle: room.tick, enabled: true)
        let end = DispatchTime.now().uptimeNanoseconds
        XCTAssertTrue(rules.searchNeeded)
        XCTAssertEqual(cause?.level, .cause)
        XCTAssertNil(cause?.target)
        rules.cacheHint(RideRules.recommendation(room))
        let live = rules.hint(room, idle: room.tick, enabled: true, deferSearch: true)
        XCTAssertEqual(live, expected)
        XCTAssertFalse(rules.searchNeeded)
        XCTAssertEqual(room.hash, hash)
        let oldUS = Double(end - split) / 1000
        let newUS = Double(split - start) / 1000
        print("INV-68 idle probe tick \(room.tick) syncUS \(oldUS) deferredUS \(newUS)")
    }
}
