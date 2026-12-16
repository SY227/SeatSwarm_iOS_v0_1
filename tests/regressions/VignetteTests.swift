import Foundation
import SeatCore
import XCTest

final class VignetteTests: XCTestCase {
    func testVignetteBindings() throws {
        struct Vignette: Decodable {
            let venue: Venue
            let beat: String
            let milliseconds: Int
            let voice: String
            let answer: String
        }
        let file = URL(fileURLWithPath: "content/vignettes.json")
        let entries = try JSONDecoder().decode([Vignette].self, from: Data(contentsOf: file))
        XCTAssertEqual(entries.map(\.venue), Venue.allCases)
        XCTAssertEqual(
            entries.map(\.beat),
            ["blockedView", "oneOfEach", "sharedBlanket", "peekaboo", "wrongWay", "earmuffs"])
        for entry in entries {
            XCTAssertTrue((2000...4000).contains(entry.milliseconds))
            for name in [entry.voice, entry.answer] {
                XCTAssertTrue(FileManager.default.fileExists(atPath: "app/Assets/Sound/\(name).wav"))
            }
        }
    }
}
