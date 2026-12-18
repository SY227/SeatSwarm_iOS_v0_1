import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class CommuterRouteTests: XCTestCase {
    func testAccessUsesClearedBusInsteadOfTheNextStopOrAPurchasePrompt() throws {
        let stages = try StageCatalog.load()
        var journey = Journey(validatedStages: stages)
        XCTAssertTrue(journey.send(.skip))
        for count in 0...8 {
            let cleared = journey.lanterns(for: 8) > 0
            for venue in Venue.allCases {
                for pass in Entitlement.allCases {
                    let expected = pass != .free || (venue == .bus && count == 8)
                    XCTAssertEqual(
                        CommuterChoice.available(venue, busCleared: cleared, entitlement: pass), expected)
                }
            }
            if count < 8 {
                let ticks = stages[count].duration
                XCTAssertTrue(journey.send(.finish(happyTicks: ticks, elapsed: ticks, swaps: 1)))
            }
        }
        XCTAssertEqual(journey.screen, .transition(9))
        let saved = try journey.encoded()
        let restored = Journey.load(saved, validatedStages: stages)
        XCTAssertTrue(
            CommuterChoice.available(.bus, busCleared: restored.lanterns(for: 8) > 0, entitlement: .free))
        XCTAssertFalse(CommuterChoice.available(.cafe, busCleared: true, entitlement: .free))
    }

    func testRushResultPrintsActualCountsAfterWinAndLoss() throws {
        let choice = CommuterChoice.rush(.bus, seed: RushSeed(893), index: 3)
        let route = try XCTUnwrap(choice.verified(in: StageCatalog.load()))
        guard case .rush(let wave) = route else { return XCTFail("Wrong mode") }
        XCTAssertEqual(wave.resultLine(cleared: true, best: 3), "Waves cleared · 3    Personal best · 3")
        XCTAssertEqual(wave.resultLine(cleared: false, best: 12), "Waves cleared · 2    Personal best · 12")
    }

    func testOnlyThisSolvedWaveAdvancesAndRetryReturnsToItsFirstDeal() throws {
        let stages = try StageCatalog.load()
        let seed = RushSeed(893)
        let start = CommuterChoice.rush(.bus, seed: seed, index: 1)
        let route = try XCTUnwrap(start.verified(in: stages))
        guard case .rush(let wave) = route else { return XCTFail("Wrong mode") }
        var room = State(stage: route.stage, seed: route.seed, commitGuard: false)
        XCTAssertNil(route.nextWave(after: room))
        for move in wave.witness {
            for _ in 0..<room.tuning.seatGraceTicks { room.advance() }
            room.advance([.drop(move.mover, move.to)])
            for _ in 0..<room.tuning.animTicks { room.advance() }
        }
        XCTAssertTrue(room.happy)
        let next = try XCTUnwrap(route.nextWave(after: room)?.verified(in: stages))
        guard case .rush(let onward) = next else { return XCTFail("Wrong mode") }
        XCTAssertEqual(onward.seed, seed)
        XCTAssertEqual(onward.venue, .bus)
        XCTAssertEqual(onward.index, 2)
        XCTAssertNil(next.nextWave(after: room))
        let restart = try XCTUnwrap(next.restart.verified(in: stages))
        XCTAssertEqual(restart.stage.fingerprint, route.stage.fingerprint)
        XCTAssertEqual(restart.seed, seed.rawValue)
        let remix = try XCTUnwrap(CommuterChoice.remix(.bus).verified(in: stages))
        XCTAssertEqual(remix.stage.remix, .bus)
        XCTAssertNil(remix.nextWave(after: room))
        XCTAssertEqual(remix.restart.verified(in: stages)?.stage.fingerprint, remix.stage.fingerprint)
    }

    func testAnUnavailableBoardCannotFallThroughToCampaign() {
        for venue in Venue.allCases {
            XCTAssertNil(CommuterChoice.rush(venue, seed: RushSeed(12), index: 1).verified(in: []))
            XCTAssertNil(CommuterChoice.remix(venue).verified(in: []))
        }
    }
}
