import StageIO
import XCTest

final class CutoutTests: XCTestCase {
    // A landscape sensor opening spans about 131 art units at the center of
    // the left or right edge. Protect a 210-unit silhouette plus a small margin.
    func testFrontSeatsClearTheSensorInEitherOrientation() throws {
        for stage in try StageCatalog.load() {
            for seat in stage.graph.seats where seat.row == 0 {
                XCTAssertGreaterThanOrEqual(min(seat.x, 1849 - seat.x), 246, "Stage \(stage.id)")
            }
        }
    }
}
