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
