import SeatCore
import SeatFlow
import StageIO
import XCTest

final class BufferedRingTests: XCTestCase {
    func testINV149PreviewTracksTheCurrentTargetWithoutLag() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        for stage in stages {
            let room = State(stage: stage)
            var cursor = RingCursor()
            for source in room.graph.ids {
                cursor.update(selected: source, hover: nil, quiet: false, graph: room.graph)
                for target in room.graph.ids.reversed() {
                    let before = cursor.visible?.origin
                    let changed = cursor.update(
                        selected: source, hover: target, quiet: true, graph: room.graph)
                    if before != target { XCTAssertTrue(changed) }
                    let ring = try XCTUnwrap(cursor.visible)
                    XCTAssertEqual(ring.origin, target)
                    let direct = Set(Adjacency.neighbours(of: target, in: room.graph).map(\.seat))
                    XCTAssertEqual(ring.seats, direct)
                    XCTAssertEqual(
                        ring.seats.union(ring.outer), Adjacency.earshot(of: target, in: room.graph))
                    XCTAssertTrue(ring.seats.isDisjoint(with: ring.outer))
                    XCTAssertFalse(
                        cursor.update(selected: source, hover: target, quiet: true, graph: room.graph))
                }
                cursor.update(selected: source, hover: nil, quiet: false, graph: room.graph)
                XCTAssertEqual(cursor.visible?.origin, source)
                XCTAssertTrue(cursor.visible?.outer.isEmpty == true)
                cursor.update(selected: nil, hover: nil, quiet: false, graph: room.graph)
                XCTAssertNil(cursor.visible)
            }
        }
    }

    func testINV150EverySeatKeepsItsInputAndReleaseDisposition() throws {
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            let original = room.hash
            let occupants = room.graph.ids.map { room.seating.occupant($0) }
            var cursor = RingCursor()
            for origin in room.graph.ids {
                for target in room.graph.ids {
                    let prior = SeatRelease(origin: origin, target: target)
                    cursor.update(selected: origin, hover: target, quiet: true, graph: room.graph)
                    let drawn = try XCTUnwrap(cursor.visible?.origin)
                    XCTAssertEqual(SeatRelease(origin: origin, target: drawn), prior)
                    XCTAssertEqual(room.seating.occupant(drawn), occupants[target.raw])
                }
            }
            XCTAssertEqual(room.hash, original)
        }
    }
}
