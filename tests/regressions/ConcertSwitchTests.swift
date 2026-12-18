import SeatCore
import SeatFlow
import StageIO
import XCTest

final class ConcertSwitchTests: XCTestCase {
    func testEntryFacesCoverCampaignStartsAndConcertSceneryChanges() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        var switches = 0
        for stage in stages {
            var room = State(stage: stage, commitGuard: false)
            let prepared = stage.cast.flatMap { PeekRow.presentations(for: $0, in: room) }
            var list = PeekList()
            let last = stage.id == 48 ? 13440 : 0
            for tick in stride(from: 0, through: last, by: 1680) {
                for _ in room.tick..<tick { room.advance() }
                XCTAssertEqual(room.tick, tick)
                XCTAssertTrue(list.refresh(room, reading: RuleReadout(room), dragging: false))
                XCTAssertEqual(list.rows.count, stage.cast.count)
                for row in list.rows where room.seating.seat(of: row.rider) != nil {
                    XCTAssertTrue(prepared.contains(row), "Stop \(stage.id) tick \(tick) \(row.spoken)")
                }
                if stage.id == 48 {
                    let cat = try XCTUnwrap(list.rows.first { $0.rider == .cat })
                    XCTAssertEqual(cat.status, tick.isMultiple(of: 3360) ? .unhappy : .happy)
                    if tick > 0 { switches += 1 }
                }
            }
        }
        XCTAssertEqual(switches, 8)
    }
}
