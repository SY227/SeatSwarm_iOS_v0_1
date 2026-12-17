import SeatCore
import SeatFlow
import XCTest
@testable import StageIO

final class StageGlyphTests: XCTestCase {
    func testINV162EveryReadoutUsesAnEntryGlyph() throws {
        let campaign = try StageCatalog.load()
        let daily = try DailySeat()
        let cards = try DailyDeal.cards.indices.map { try daily.generate(date: $0).stage }
        XCTAssertEqual(campaign.count, 48)
        XCTAssertEqual(cards.count, 72)
        for stage in campaign + cards + [.legacy] {
            var room = State(stage: stage)
            let glyphs = StageGlyphs.required(for: room)
            let ticks = Set(stage.events.map(\.at) + stage.timeline.map(\.at) + [0])
            for tick in ticks.sorted() {
                while room.tick < tick && !room.ended { room.advance() }
                let checklist = RuleReadout(room)
                XCTAssertTrue(glyphs.isSuperset(of: checklist.lines.map(\.glyph)))
                for rider in stage.cast {
                    let reading = RuleReadout(room, selected: rider)
                    XCTAssertTrue(glyphs.isSuperset(of: reading.lines.map(\.glyph)))
                    let signs = reading.signs(for: rider, mode: .always)
                    XCTAssertTrue(glyphs.isSuperset(of: signs.map(\.glyph)))
                }
            }
        }
    }
}
