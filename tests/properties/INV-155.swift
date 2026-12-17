import SeatCore
import SeatFlow
import StageIO
import XCTest

final class TimedLanternTests: XCTestCase {
    /// Modern results always record the first all-happy tick. The legacy
    /// score-only migration path has its own Build 5 regression fixtures.
    func testINV155LanternsIgnoreMoveCount() throws {
        var checks = 0
        for stage in try StageCatalog.load() {
            let bar = try XCTUnwrap(stage.lanterns.bar)
            let gold = bar.gold.ticks
            let silver = bar.silver.ticks
            let points = [0, gold - 1, gold, gold + 1, silver, silver + 1, stage.duration]
            for first in points where (0...stage.duration).contains(first) {
                for swaps in [0, 1, stage.lanterns.moves, stage.lanterns.moves + 3, Int.max] {
                    var route = Journey(validatedStages: [stage])
                    XCTAssertTrue(route.send(.elapsed))
                    route.recordFirstHappy(first)
                    XCTAssertTrue(route.send(.finish(happyTicks: 1, elapsed: stage.duration, swaps: swaps)))
                    XCTAssertEqual(route.lastAward, bar.award(firstHappy: first))
                    checks += 1
                }
            }
            let receipt = MoveReceipt(State(stage: stage))
            let hundredths = try XCTUnwrap(receipt.goldHundredths)
            XCTAssertGreaterThanOrEqual(hundredths * Ride.hz, gold * 100)
            XCTAssertLessThan(hundredths * Ride.hz, (gold + 1) * 100)
            if bar.includesChange {
                XCTAssertTrue(receipt.completion.hasSuffix("Gold for all happy when the street opens"))
            } else {
                XCTAssertTrue(receipt.completion.contains("all happy by"))
            }
        }
        XCTAssertEqual(MoveReceipt.seconds(444), "7.4")
        XCTAssertEqual(MoveReceipt.seconds(1200), "20")
        print("INV-155 checked \(checks) award decisions with varied move counts.")
    }
}
