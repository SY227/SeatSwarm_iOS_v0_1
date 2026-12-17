import Foundation
import SeatCore
import SeatPersonas
import StageIO
import XCTest

final class LanternHoldoutTests: XCTestCase {
    /// Keep native observations independent of the bar fitter. First-happy
    /// times, not awards, are the only measurements consumed by Python.
    func testINV157IndependentSeeds() throws {
        let seeds = 1227...3226
        XCTAssertEqual(seeds.count, 2000)
        XCTAssertFalse(seeds.overlaps(227...426))
        let rooms = try StageCatalog.load()
        XCTAssertEqual(rooms.map(\.id), Array(1...48))
        let output = ProcessInfo.processInfo.environment["HOLDOUT_OUTPUT"]
        var csv = "stop,seed,human,novice,misses,attempts,undos\n"
        for stage in rooms {
            var player = LanternPersona()
            let bar = try XCTUnwrap(stage.lanterns.bar)
            var gold = 0
            var silver = 0
            var fast = 0
            let trials = output == nil ? 1 : seeds.count
            for seed in seeds.prefix(trials) {
                let h = player.play(stage, seed: UInt64(seed), novice: false, openingOnly: true)
                let n = player.play(stage, seed: UInt64(seed), novice: true, openingOnly: true)
                XCTAssertLessThanOrEqual(h.undos, h.misses)
                XCTAssertLessThanOrEqual(h.misses, h.attempts)
                gold += bar.award(firstHappy: h.firstHappy) == 3 ? 1 : 0
                silver += bar.award(firstHappy: h.firstHappy) >= 2 ? 1 : 0
                fast += bar.award(firstHappy: n.firstHappy) == 3 ? 1 : 0
                csv += "\(stage.id),\(seed),\(h.firstHappy ?? -1),\(n.firstHappy ?? -1),"
                csv += "\(h.misses),\(h.attempts),\(h.undos)\n"
            }
            if output != nil {
                print("INV-157 stop \(stage.id) gold \(gold) silver+ \(silver) novice \(fast) of \(trials)")
            }
        }
        if let output {
            try csv.write(toFile: output, atomically: true, encoding: .utf8)
        }
    }
}
