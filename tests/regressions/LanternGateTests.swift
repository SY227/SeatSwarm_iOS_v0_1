import Foundation
import SeatCore
import StageIO
import XCTest

final class LanternGateTests: XCTestCase {
    func testINV168RejectMissingWrongOrUnrelatedGates() throws {
        let path = StageFixtures.root.appendingPathComponent("content/stages/cafe/09.json")
        let file = try StageFixtures.object(Data(contentsOf: path))
        let targets = try XCTUnwrap(file["lanterns"] as? [String: Any])
        let original = try XCTUnwrap(targets["bar"] as? [String: Any])
        func decode(_ gold: Int, _ silver: Int, _ gate: Int?) throws -> StageDefinition {
            var raw = file
            var awards = targets
            var bar = original
            bar["gold"] = ["ticks": gold]
            bar["silver"] = ["ticks": silver]
            if let gate {
                bar["gate"] = ["event": ["tick": gate]]
            } else {
                bar.removeValue(forKey: "gate")
            }
            awards["bar"] = bar
            raw["lanterns"] = awards
            return try StageCatalog.decode(StageFixtures.bytes(raw))
        }
        for tick in 1199...1201 {
            XCTAssertThrowsError(try decode(tick, 1764, nil))
            XCTAssertThrowsError(try decode(444, tick, nil))
            XCTAssertThrowsError(try decode(tick, 1764, 2400))
            XCTAssertNoThrow(try decode(tick, 1764, 1200))
            XCTAssertNoThrow(try decode(444, tick, 1200))
        }
        XCTAssertNoThrow(try decode(1198, 1202, nil))
        XCTAssertThrowsError(try decode(1198, 1202, 1200))
        XCTAssertThrowsError(try decode(1201, 2400, 1200))
        XCTAssertThrowsError(try decode(1201, 1764, 1201))
    }

    func testINV168EditedSourceCannotInheritFrozenGate() throws {
        for name in ["theater/17", "ferry/37"] {
            let url = StageFixtures.root.appendingPathComponent("content/stages/\(name).json")
            var data = try Data(contentsOf: url)
            XCTAssertNoThrow(try StageCatalog.decode(data))
            data.append(32)
            XCTAssertThrowsError(try StageCatalog.decode(data))
        }
    }
}
