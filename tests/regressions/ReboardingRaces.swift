import Foundation
import SeatCore
import XCTest

/// Reduced inputs from the first Build 6 overnight sessions. The critical
/// tick is the return of Dog or Skunk while a drop is already travelling.
final class ReboardingRaces: XCTestCase {
    func testAllRecordedReturnRaces() throws {
        let path = StageFixtures.root.appendingPathComponent("replays/seeds/reboarding-v06.json")
        let trials = try JSONDecoder().decode([Replay].self, from: Data(contentsOf: path))
        XCTAssertEqual(trials.count, 99)
        for trace in trials {
            try trace.validate()
            var s = State(seed: trace.seed, tuning: trace.tuning, commitGuard: trace.commitGuard)
            var n = 0
            while s.tick < trace.ticks {
                var events = [InputEvent]()
                while n < trace.inputs.count && trace.inputs[n].tick == s.tick + 1 {
                    events.append(trace.inputs[n].event)
                    n += 1
                }
                s.advance(events)
            }
            for _ in 0...trace.tuning.animTicks {
                XCTAssertTrue(s.violations().isEmpty, "Return race at seed \(trace.seed) tick \(s.tick)")
                s.advance()
            }
        }
    }
}
