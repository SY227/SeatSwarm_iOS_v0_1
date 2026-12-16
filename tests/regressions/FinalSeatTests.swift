import Foundation
import XCTest

/// The app is a separate Xcode target. Require the completion gate at all three
/// entry points that formerly allowed a finished room to be replaced before
/// its result was consumed. The integration probe also sends a spoken choice.
final class FinalSeatTests: XCTestCase {
    func testNoRestartOrExitDuringCampaignFinish() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("app")
        guard FileManager.default.fileExists(atPath: app.path) else {
            throw XCTSkip("The mutation-only package does not ship the iOS target.")
        }
        let scene = try String(
            contentsOf: app.appendingPathComponent("Render/Gameplay/RideScene.swift"), encoding: .utf8)
        let controller = try String(
            contentsOf: app.appendingPathComponent("RideController.swift"), encoding: .utf8)
        for hook in ["func chooseSpoken(", "func touchesBegan("] {
            let begin = try XCTUnwrap(scene.range(of: hook)?.upperBound)
            let entry = scene[begin...].prefix(340)
            let guardPosition = try XCTUnwrap(entry.range(of: "awaitingAdvance")?.lowerBound, hook)
            let restart = try XCTUnwrap(entry.range(of: "reset(")?.lowerBound, hook)
            XCTAssertLessThan(guardPosition, restart, hook)
        }
        XCTAssertTrue(controller.contains("!game.awaitingAdvance"))
    }
}
