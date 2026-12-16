import Foundation
import StageIO
import XCTest
@testable import SeatCore

final class ExteriorTests: XCTestCase {
    func testExteriorDeterminism() throws {
        let stages = try StageCatalog.load()
        for stage in stages {
            let seed = UInt64(stage.id) &* 0x5A81
            var a = State(stage: stage, seed: seed)
            var b = State(stage: stage, seed: seed)
            var control = State(stage: stage, seed: seed, commitGuard: false, exteriorSystemic: false)
            var stream = TouchStream(seed: seed)
            let offset = a.scenicOffset
            XCTAssertTrue((0...1023).contains(offset))
            var index = 0
            for tick in 0...stage.duration {
                if tick != 0 {
                    let touches = stream.events(for: a)
                    a.advance(touches)
                    b.advance(touches)
                    control.advance()
                }
                if index + 1 < stage.timeline.count && stage.timeline[index + 1].at == tick { index += 1 }
                guard a.phase == index, a.exterior == stage.timeline[index], a.exterior == b.exterior,
                    a.scenicOffset == offset, b.scenicOffset == offset, control.exterior == a.exterior,
                    control.scenicOffset == offset, a.hash == b.hash
                else {
                    return XCTFail(
                        "Exterior or hash diverged at stage \(stage.id), seed \(seed), tick \(tick)")
                }
            }
        }
    }

    func testHashIncludesScenery() throws {
        // Alter only the initial light. Every seat and preference remains unchanged.
        // If hash serialization drops the exterior this pair will compare equal.
        let file = try XCTUnwrap(StageFixtures.files.first)
        let bytes = try Data(contentsOf: file)
        let a = try StageCatalog.decode(bytes)
        var raw = try StageFixtures.object(bytes)
        var phases = try XCTUnwrap(raw["timeline"] as? [[String: Any]])
        phases[0]["light"] = (a.timeline[0].light + 1) % 101
        raw["timeline"] = phases
        let b = try StageCatalog.decode(StageFixtures.bytes(raw))
        let before = State(stage: a, exteriorSystemic: false)
        let after = State(stage: b, exteriorSystemic: false)
        XCTAssertEqual(before.moods, after.moods)
        XCTAssertNotEqual(before.exterior, after.exterior)
        XCTAssertNotEqual(before.hash, after.hash)
    }
}
