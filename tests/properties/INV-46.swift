import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class RiderSignLayoutTests: XCTestCase {
    func testINV46TwoHundredSeatingsPerStage() throws {
        var rng = RNG(seed: 12742)
        let play = SEProjection.frame
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            var seats = stage.graph.ids.filter { !stage.reserved.contains($0.raw) }
            for sample in 0..<200 {
                var anchors = [SignAnchor]()
                for (i, who) in stage.cast.enumerated() {
                    seats.swapAt(i, i + rng.next(seats.count - i))
                    let foot = SEProjection.foot(stage.graph[seats[i]])
                    let anchor = SignAnchor(
                        x: Int((foot.x - play.minX).rounded()),
                        foot: Int((foot.y - play.minY).rounded()),
                        height: Int(SEProjection.height.rounded()),
                        count: room.rules(who).filter(\.need).count)
                    anchors.append(anchor)
                }
                let boxes = SignLayout.place(
                    anchors, width: Int(play.width), height: Int(play.height),
                    size: SignLayout.height(for: 56, tablet: false))
                XCTAssertEqual(boxes.count, stage.cast.count)
                for (i, b) in boxes.enumerated() where anchors[i].count > 0 {
                    let tag = "Stop \(stage.id), seating \(sample), rider \(i)"
                    XCTAssertGreaterThanOrEqual(b.height, 22, tag)
                    XCTAssertGreaterThanOrEqual(b.iconSize, 16, tag)
                    XCTAssertGreaterThanOrEqual(b.badgeSize, 9, tag)
                    XCTAssertTrue(b.x >= 0 && b.y >= 0, tag)
                    XCTAssertTrue(b.right <= Int(play.width) && b.bottom <= Int(play.height), tag)
                    for j in anchors.indices {
                        if i != j {
                            XCTAssertLessThanOrEqual(
                                b.overlap(boxes[j]) * 10, min(b.area, boxes[j].area), tag)
                        }
                        let face = anchors[j].face
                        XCTAssertLessThanOrEqual(b.overlap(face) * 10, min(b.area, face.area), tag)
                    }
                }
            }
        }
    }
}
