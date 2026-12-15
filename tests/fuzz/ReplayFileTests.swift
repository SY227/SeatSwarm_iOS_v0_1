import Foundation
import XCTest

@testable import SeatCore

final class ReplayFileTests: XCTestCase {
    private func load(_ bytes: Data) throws -> Replay {
        guard Replay.validBytes(Array(bytes)) else { throw Validation.input }
        let replay = try JSONDecoder().decode(Replay.self, from: bytes)
        try replay.validate()
        return replay
    }

    func testTruncationAndMalformedRecords() throws {
        let replay = Replay(
            seed: 227, tuning: Tuning(), commitGuard: true,
            inputs: [
                Command(tick: 1, event: .drop(.owl, SeatID(2))), Command(tick: 4, event: .cancel(.owl)),
            ], ticks: 9)
        let bytes = try JSONEncoder().encode(replay)
        XCTAssertNoThrow(try load(bytes))
        for count in 0..<bytes.count {
            XCTAssertThrowsError(try load(bytes.prefix(count)))
        }
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
        let invalid: [(String, Any)] = [
            ("version", -1), ("version", 99_999), ("venueId", "unknown"),
            ("seed", -1), ("ticks", -1), ("ticks", 3), ("ticks", Int.max),
            ("inputs", NSNull()), ("tuning", [:] as [String: Int]),
        ]
        for (key, bad) in invalid {
            var changed = object
            changed[key] = bad
            let data = try JSONSerialization.data(withJSONObject: changed)
            XCTAssertThrowsError(try load(data), "Accepted \(key)=\(bad)")
        }
        for bad in [[1, 0], [1, 10], [4, 3]] {
            var trial = object
            var commands = try XCTUnwrap(object["inputs"] as? [[String: Any]])
            commands[0]["tick"] = bad[0]
            commands[1]["tick"] = bad[1]
            trial["inputs"] = commands
            let data = try JSONSerialization.data(withJSONObject: trial)
            XCTAssertThrowsError(try load(data))
        }
        // Random single-byte corruption may still be valid JSON and describe
        // a different legal ride. In that case require safe complete decoding.
        var rng = RNG(seed: 0xBAD)
        for _ in 0..<(deep ? 10_000 : 128) {
            var fuzz = bytes
            let offset = rng.next(fuzz.count)
            fuzz[offset] ^= UInt8(1 + rng.next(255))
            if let result = try? load(fuzz) {
                XCTAssertEqual(result.hashes().count, result.ticks)
            }
        }
    }
}

extension ReplayFileTests {
    /// Swift 6.0.3 may trap while decoding malformed object *keys*. Reject
    /// the damaged bytes at the wire boundary before asking Foundation.
    func testInvalidKeyBytesAreRejectedBeforeJSONDecoder() {
        for byte: UInt8 in [0, 9, 10, 13, 31, 92, 0x80, 0xF5, 255] {
            let key: [UInt8] = [123, 34, byte, 34, 58, 49, 125]
            XCTAssertFalse(Replay.validBytes(key))
        }
        XCTAssertTrue(Replay.validBytes(Array("{\n\t\"version\": 1\n}".utf8)))
    }
}
