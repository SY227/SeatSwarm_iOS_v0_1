import SeatCore
import SeatFlow
import StageIO
import XCTest

final class QuietSpeechTests: XCTestCase {
    func testINV169QuietAndNonDirectionalSpeech() throws {
        var quiet = 0
        var other = 0
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            var list = PeekList()
            list.refresh(room, reading: RuleReadout(room), dragging: false)
            for row in list.rows {
                if row.glyph == .quiet {
                    XCTAssertTrue(row.spoken.contains("Wants quiet (no chatter within two seats)"))
                    XCTAssertFalse(row.spoken.contains("dashed"))
                    quiet += 1
                }
                if row.glyph == nil || row.glyph == .window || row.glyph == .openView {
                    XCTAssertFalse(row.spoken.contains("Neighbours"))
                    other += 1
                }
            }
        }
        XCTAssertGreaterThan(quiet, 0)
        XCTAssertGreaterThan(other, 0)
    }
}
