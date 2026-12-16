import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class AccessibleRideTests: XCTestCase {
    func testOneTapAdvancesOneRungFromTheVisibleHint() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.isTutorial })
        let room = State(stage: stage)
        let before = room.hash
        var rules = RideRules()
        let available = try XCTUnwrap(rules.hint(room, idle: 0, enabled: true, requested: true))
        var request: RideHint.Level?
        for level in [RideHint.Level.cause, .trail, .ghost, .ghost] {
            request = RideHint.next(after: request, visible: nil)
            let shown = available.showing(request)
            XCTAssertEqual(shown.level, level)
            XCTAssertEqual(shown.rider, .duckling)
            XCTAssertEqual(shown.target, level == .cause ? nil : available.target)
        }
        XCTAssertEqual(RideHint.next(after: nil, visible: 1), .trail)
        XCTAssertEqual(RideHint.next(after: nil, visible: 2), .ghost)
        XCTAssertEqual(available.showing(nil), available)
        XCTAssertEqual(available.showing(.cause, idle: 4 * Ride.hz, tutorial: true).level, .trail)
        XCTAssertEqual(available.showing(.cause, idle: 4 * Ride.hz).level, .cause)
        XCTAssertEqual(available.showing(.trail, idle: 30 * Ride.hz).level, .ghost)
        XCTAssertEqual(room.hash, before)
    }

    func testInstructionIsOnPaperAndToolsAreAccessible() throws {
        let app = StageFixtures.root.appendingPathComponent("app")
        guard FileManager.default.fileExists(atPath: app.path) else {
            throw XCTSkip("The mutation package omits the app target.")
        }
        func source(_ path: String) throws -> String {
            try String(contentsOf: app.appendingPathComponent(path), encoding: .utf8)
        }
        let entry = try source("Render/Story/RideCards.swift")
        XCTAssertFalse(entry.contains("line(beat,"))
        let note = try source("Render/Story/RideNote.swift")
        for token in ["next.instruction", "ride.hint", "ride.undo", "preferredContentSizeCategory"] {
            XCTAssertTrue(note.contains(token), token)
        }
        let seats = try source("Input/SeatAccess.swift")
        for token in ["Move to seat…", "UIAccessibilityCustomRotor", "scene.chooseSpoken(", "rider.marker."] {
            XCTAssertTrue(seats.contains(token), token)
        }
    }
}
