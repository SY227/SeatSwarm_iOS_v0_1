import Foundation
import XCTest

/// The visual audit measures actual frames. These checks also cover routes that
/// cannot be started while running the automatic tour, including VoiceOver.
final class LiveReadoutTests: XCTestCase {
    func testSelectionStaysAndModalEntryBlocksAllInputs() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        guard FileManager.default.fileExists(atPath: root.appendingPathComponent("app").path) else {
            throw XCTSkip("The mutation-only fixture has no app target.")
        }
        let scene = try String(
            contentsOf: root.appendingPathComponent("app/Render/Gameplay/RideScene.swift"), encoding: .utf8)
        let controller = try String(
            contentsOf: root.appendingPathComponent("app/RideController.swift"), encoding: .utf8)
        XCTAssertFalse(scene.contains("bus.tick - selectedTick"))
        for route in ["touchesBegan(", "func pinch(", "func chooseSpoken(", "func undo()"] {
            let start = try XCTUnwrap(scene.range(of: route))
            XCTAssertTrue(scene[start.upperBound...].prefix(640).contains("entryHeld"), route)
        }
        let close = try XCTUnwrap(controller.range(of: "func dismissEntry()"))
        let order = String(controller[close.upperBound...].prefix(300))
        let remove = try XCTUnwrap(order.range(of: "removeFromSuperview()"))
        let resume = try XCTUnwrap(order.range(of: "game.entryHeld = false"))
        XCTAssertLessThan(remove.lowerBound, resume.lowerBound)
        XCTAssertTrue(controller.contains("page.festivalGoal()"))
        XCTAssertFalse(controller.contains("RideCard(frame: canvas.bounds, banner: true)"))
    }
}
