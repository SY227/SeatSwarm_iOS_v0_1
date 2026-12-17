import SeatCore
import SeatFlow
import StageIO
import XCTest

final class PrewarmTests: XCTestCase {
    func testPostcardAndReturningRiderHaveArtBeforeTheyAppear() throws {
        let stages = try StageCatalog.load()
        var visits = 0
        for stage in stages {
            guard let visit = StoryVisit(stage) else { continue }
            visits += 1
            let first = State(stage: stage)
            let available = StageGlyphs.required(for: first)
            XCTAssertTrue(available.contains(RuleGlyph(visit.wish)))
            XCTAssertTrue(available.isSuperset(of: [.near(.cat), .near(.bunny), .window]))
        }
        XCTAssertGreaterThan(visits, 0)
    }
}

final class SweepMotionTests: XCTestCase {
    func testChainSparkPositionsAndPhaseDurations() throws {
        XCTAssertEqual(SweepMotion.count, 12)
        for index in 0..<SweepMotion.count {
            let wait = index * 310_000 / 11
            let initial = try XCTUnwrap(SweepMotion.sample(index, elapsedUS: wait - 1))
            XCTAssertEqual(initial.opacityMilli, 0)
            XCTAssertEqual(initial.riseMilli, 0)
            let top = try XCTUnwrap(SweepMotion.sample(index, elapsedUS: wait + 50_000))
            XCTAssertEqual(top.opacityMilli, 1000)
            XCTAssertEqual(top.riseMilli, 0)
            let middle = try XCTUnwrap(SweepMotion.sample(index, elapsedUS: wait + 175_000))
            XCTAssertEqual(middle.opacityMilli, 500)
            XCTAssertEqual(middle.riseMilli, 27_000)
            XCTAssertNil(SweepMotion.sample(index, elapsedUS: wait + 300_000))
        }
    }
}
