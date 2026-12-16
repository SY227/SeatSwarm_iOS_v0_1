import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class SignContextTests: XCTestCase {
    func testTutorialDoesNotRepeatTheSameWishInItalic() throws {
        let tutorial = try XCTUnwrap(StageCatalog.load().first { $0.isTutorial })
        let room = State(stage: tutorial)
        let selected = RuleReadout(room, selected: .duckling)
        XCTAssertEqual(selected.lines.first?.text, "Wants to sit with Mum")
        XCTAssertNil(selected.cue)
        let together = try XCTUnwrap(
            room.graph.ids.compactMap { room.projected(.duckling, to: $0) }.first {
                $0.satisfied(.near(.parentDuck), for: .duckling)
            })
        XCTAssertEqual(RuleReadout(together).lines.first?.status, .satisfied)
    }

    func testTodayOnlyTracksRequestsThatExistForThisRoom() throws {
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            let twist = try XCTUnwrap(RuleReadout(room).lines.first)
            let needs = stage.cast.flatMap { who in
                room.rules(who).filter { $0.need && RuleGlyph($0.preference) == twist.glyph }
                    .map { room.satisfied($0.preference, for: who) }
            }
            XCTAssertFalse(needs.isEmpty, "Stop \(stage.id)")
            XCTAssertEqual(twist.status, needs.contains(false) ? .violated : .satisfied)
        }
    }
}
