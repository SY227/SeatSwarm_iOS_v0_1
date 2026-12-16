import Foundation
import StageIO
import XCTest
@testable import SeatCore

enum StageFixtures {
    static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
    static let expectedCount = 48
    static var files: [URL] {
        get throws {
            let base = root.appendingPathComponent("content/stages")
            return try FileManager.default.contentsOfDirectory(
                at: base, includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            )
            .flatMap { directory in
                try FileManager.default.contentsOfDirectory(
                    at: directory, includingPropertiesForKeys: nil,
                    options: [.skipsHiddenFiles])
            }
            .filter { $0.pathExtension == "json" }.sorted { $0.path < $1.path }
        }
    }

    static func object(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    static func bytes(_ object: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }

    /// Independent ordered union of both schedules. A simultaneous change
    /// to lighting and seating must be resolved in the same interval.
    static func boundaries(_ stage: StageDefinition) -> [Int] {
        Set([0] + stage.events.map(\.at) + stage.timeline.map(\.at)).sorted()
    }
}
