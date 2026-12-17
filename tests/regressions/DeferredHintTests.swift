import SeatCore
import SeatFlow
import StageIO
import XCTest

final class DeferredHintTests: XCTestCase {
    func testDeferredHintUsesTheSameSnapshotAndExpiresAtLanding() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.isTutorial })
        var state = State(stage: stage)
        var sync = RideRules()
        var asyncRules = RideRules()
        let answer = try XCTUnwrap(sync.hint(state, idle: 0, enabled: true, requested: true))
        let first = asyncRules.hint(state, idle: 0, enabled: true, requested: true, deferSearch: true)
        XCTAssertTrue(asyncRules.searchNeeded)
        XCTAssertNil(first?.target)
        asyncRules.cacheHint(RideRules.recommendation(state))
        let next = asyncRules.hint(state, idle: 0, enabled: true, requested: true, deferSearch: true)
        XCTAssertFalse(asyncRules.searchNeeded)
        XCTAssertEqual(next, answer)
        let seat = try XCTUnwrap(answer.target)
        state.advance([.drop(answer.rider, seat)])
        asyncRules.observe(state)
        for _ in 0...state.tuning.animTicks where state.lastCommits.isEmpty {
            state.advance([])
            asyncRules.observe(state)
        }
        XCTAssertFalse(state.lastCommits.isEmpty)
        let after = asyncRules.hint(state, idle: 0, enabled: true, requested: true, deferSearch: true)
        XCTAssertNil(after?.target)
    }
}
