import SeatCore
@testable import SeatFlow
import StageIO
import XCTest

final class ReadingChangesTests: XCTestCase {
    func testOnlyMeaningfulChangesReachTheMargins() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 48 })
        var room = State(stage: stage, commitGuard: false)
        var display = ReadingChanges()
        func changes(
            selected: Species? = nil, dragging: Bool = false, hints: Bool = true,
            canUndo: Bool = false, pending: Bool = false
        ) -> ReadingChanges.Edits {
            display.consume(
                RuleReadout(room, selected: selected), in: room, reduced: false, dragging: dragging,
                hints: hints, canUndo: canUndo, needsPeekRefresh: pending, clock: nil, mastery: [])
        }
        XCTAssertEqual(changes(), [.tools, .note, .ticket, .clock, .stamps])
        for _ in 0..<125 {
            room.advance()
            XCTAssertTrue(changes().isEmpty)
        }
        XCTAssertEqual(changes(selected: .cat), [.note])
        XCTAssertEqual(changes(selected: .cat), [])
        XCTAssertEqual(changes(dragging: true), [.note])
        XCTAssertEqual(changes(), [.note])
        XCTAssertEqual(changes(pending: true), [.note])
        XCTAssertEqual(changes(canUndo: true), [.tools, .note])
        XCTAssertEqual(changes(hints: false, canUndo: true), [.tools, .note])
        XCTAssertEqual(changes(), [.tools, .note])
        while room.tick < 1680 { room.advance() }
        let newSide = changes()
        XCTAssertTrue(newSide.contains(.note))
        XCTAssertTrue(newSide.contains(.ticket))
        XCTAssertTrue(changes().isEmpty)
        display = ReadingChanges()
        XCTAssertTrue(changes().contains(.ticket))
    }
}
