import Foundation
import SeatCore
import SeatFlow
import SeatPersonas
import StageIO
import XCTest

final class LanternPersonaTests: XCTestCase {
    func testINV84CalibratedRoute() throws {
        let env = ProcessInfo.processInfo.environment
        let write = env["GENERATE_BARS"] == "1"
        let count = Int(env["PERSONA_SEEDS"] ?? "") ?? (write || deep ? 200 : 2)
        let report = try LanternSurvey.run(seeds: count)
        if write {
            XCTAssertEqual(count, 200)
            try report.csv.write(toFile: "swarm/reports/lantern-samples.csv", atomically: true, encoding: .utf8)
        } else if count == 200 {
            let stored = try String(contentsOfFile: "swarm/reports/lantern-samples.csv", encoding: .utf8)
            XCTAssertTrue(stored == report.csv, "Stale calibration. Re-run the generated bar survey.")
            XCTAssertTrue(report.pass)
        }
        XCTAssertEqual(report.rooms, 48)
        XCTAssertGreaterThan(report.misses, 0)
        XCTAssertGreaterThan(report.undos, 0)
    }
}
