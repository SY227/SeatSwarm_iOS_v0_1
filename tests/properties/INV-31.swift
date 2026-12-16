import Foundation
import XCTest
@testable import SeatCore

final class LegacyCompatibilityTests: XCTestCase {
    func testLegacyGoldenCompatibility() throws {
        let base = StageFixtures.root.appendingPathComponent("replays/golden")
        for (name, final): (String, UInt64) in [
            ("ride", 0x20ec41eedc13b23c), ("free", 0xfc092e6be97fe3e3), ("empty", 0),
        ] {
            let data = try Data(contentsOf: base.appendingPathComponent(name + ".json"))
            XCTAssertTrue(Replay.validBytes(Array(data)))
            let decoded = try JSONDecoder().decode(Replay.self, from: data)
            XCTAssertEqual(decoded.version, 1)
            try decoded.validate()
            let actual = decoded.hashes()
            let baseline = try String(
                contentsOf: base.appendingPathComponent(name + ".hashes"), encoding: .utf8
            )
            .split(separator: "\n").map { try XCTUnwrap(UInt64($0, radix: 16)) }
            XCTAssertEqual(actual.count, decoded.ticks, name)
            XCTAssertEqual(actual.count, baseline.count, name)
            if let first = zip(actual, baseline).enumerated().first(where: { $0.element.0 != $0.element.1 }) {
                XCTFail("v1 \(name) diverged at tick \(first.offset + 1)")
            }
            XCTAssertEqual(actual.last ?? 0, final, name)
        }
    }
}
