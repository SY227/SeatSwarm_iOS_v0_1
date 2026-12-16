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
            try report.csv.write(
                toFile: "swarm/reports/lantern-samples.csv", atomically: true, encoding: .utf8)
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

extension LanternPersonaTests {
    func testNativeLanternVariants() throws {
        guard ProcessInfo.processInfo.environment["GENERATE_BARS"] != "1" else { return }
        let room = try StageCatalog.load()[1]
        guard let bar = room.lanterns.bar else { return XCTFail("Missing calibrated bands") }
        var reader = LanternPersona()
        for novice in [false, true] {
            var a = [0, 0, 0, 0]
            var b = a
            var c = a
            for seed in 227...426 {
                let run = reader.play(room, seed: UInt64(seed), novice: novice)
                let target = room.lanterns
                // The static room ends on settle even when the cap is longer.
                let pct = run.happy * 100
                let direct = pct >= run.elapsed * target.gold && run.moves <= target.moves + 2
                a[direct ? 3 : (pct >= run.elapsed * target.silver ? 2 : 1)] += 1
                let moves = LanternBar.byMoves(swaps: run.moves, target: target)
                b[run.firstHappy == nil ? 1 : moves] += 1
                c[bar.award(firstHappy: run.firstHappy)] += 1
            }
            print(
                "S-G stop 2, novice \(novice). Bronze/silver/gold. A \(a.dropFirst()) B \(b.dropFirst()) C \(c.dropFirst())"
            )
            XCTAssertGreaterThanOrEqual(c[2] + c[3], 160)
            XCTAssertGreaterThanOrEqual(c[3], novice ? 190 : 80)
        }
    }
}
