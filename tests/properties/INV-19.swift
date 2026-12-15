import Foundation
import XCTest

final class GameplayBoundaryTests: XCTestCase {
    func testNoTextOrMetersInGameplay() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let folder = root.appendingPathComponent("app/Render/Gameplay")
        // The isolated mutation package copies only SeatCore and its test inputs.
        guard FileManager.default.fileExists(atPath: folder.path) else {
            throw XCTSkip("Use the full checkout for the gameplay source audit.")
        }
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        XCTAssertFalse(files.isEmpty)
        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            for symbol in [
                "SKLabelNode", "UILabel", "UIProgressView", "UISlider", "CATextLayer", "UITextView",
            ] {
                XCTAssertFalse(source.contains(symbol), file.lastPathComponent + " contains " + symbol)
            }
        }
    }
}
