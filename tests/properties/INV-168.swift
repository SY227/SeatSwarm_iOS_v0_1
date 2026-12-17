import SeatCore
import StageIO
import XCTest

final class LanternScheduleTests: XCTestCase {
    func testINV168EveryThresholdAcrossCampaignAndDaily() throws {
        let campaign = try StageCatalog.load()
        XCTAssertEqual(campaign.map(\.id), Array(1...48))
        var boundaries = [Int: Int]()
        for stage in campaign {
            let bar = try XCTUnwrap(stage.lanterns.bar)
            let changes = StageFixtures.boundaries(stage)
            let near = changes.filter { abs($0 - bar.gold.ticks) <= 1 || abs($0 - bar.silver.ticks) <= 1 }
            switch bar.gate {
            case .none: XCTAssertTrue(near.isEmpty)
            case .event(let tick):
                XCTAssertEqual(near, [tick])
                boundaries[stage.id] = tick
            }
        }
        XCTAssertEqual(boundaries, [9: 1200, 17: 1340, 37: 2811])
        let generator = try DailySeat()
        for day in 0..<72 {
            let daily = try generator.generate(date: day)
            XCTAssertNil(daily.stage.lanterns.bar)
        }
    }
}
