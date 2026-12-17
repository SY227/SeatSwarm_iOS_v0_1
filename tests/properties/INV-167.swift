import SeatCore
import SeatFlow
import SeatPersonas
import StageIO
import XCTest

final class EventLanternTests: XCTestCase {
    func testINV167StreetOpeningDoesNotRepriceTheLastGoldTick() throws {
        let stages = try StageCatalog.load()
        let stage = try XCTUnwrap(stages.first { $0.id == 9 })
        let bar = try XCTUnwrap(stage.lanterns.bar)
        XCTAssertEqual(bar.gate, .event(tick: 1200))
        XCTAssertEqual(bar.gold.ticks, 1201)
        XCTAssertEqual(bar.award(firstHappy: 1200), 3)
        XCTAssertEqual(bar.award(firstHappy: 1201), 3)
        XCTAssertEqual(bar.award(firstHappy: 1202), 2)
        // The fixed persona samples after its wait loop. The game can
        // already see a happy room on the street change itself.
        var player = LanternPersona()
        var live = RideRules()
        let trial = player.play(stage, seed: 1231, novice: false, openingOnly: true) { room in
            if room.tick == 1200 {
                XCTAssertEqual(room.exterior.scenery, .street)
                live.observe(room)
            }
        }
        XCTAssertEqual(live.firstHappyTick, 1200)
        XCTAssertEqual(trial.firstHappy, 1201)
        let result = MoveReceipt(State(stage: stage))
        XCTAssertEqual(result.completion, "0 moves · par 9 · Gold for all happy when the street opens")
        XCTAssertEqual(result.completion.split(separator: "·").last?.split(separator: " ").count, 8)
        let gates = stages.filter { $0.lanterns.bar?.includesChange == true }
        XCTAssertEqual(gates.map(\.id), [9])
    }
}
