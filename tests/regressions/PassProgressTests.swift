import SeatCore
import SeatFlow
import StageIO
import XCTest

/// INV-41. A pass is an entry condition, never an input to scoring or persistence.
/// Rehearse declining a purchase and losing a previously available entitlement.
final class PassProgressTests: XCTestCase {
    func testLeavePassPromptWithoutLosingAnyProgress() throws {
        let stages = try StageCatalog.load()
        var fresh = Journey(validatedStages: stages)
        var legacy = Journey(stages: stages)
        for event in [FlowEvent.skip, .journey, .play(1)] {
            XCTAssertTrue(legacy.send(event))
        }
        XCTAssertTrue(fresh.send(.elapsed))
        for stage in stages.prefix(8) {
            let ticks = stage.duration
            XCTAssertTrue(legacy.send(.complete(happyTicks: ticks)))
            XCTAssertTrue(fresh.send(.finish(happyTicks: ticks, elapsed: ticks, swaps: 1)))
        }
        XCTAssertEqual(fresh.totalLanterns, 24)
        XCTAssertEqual(fresh.screen, .transition(9))
        let migrated = Journey.load(try legacy.encoded(), validatedStages: stages)
        XCTAssertEqual(migrated.totalLanterns, 8)
        for original in [fresh, migrated] {
            var route = original
            let before = try route.encoded()
            if case .transition = route.screen {
                XCTAssertTrue(route.send(.elapsed))
            } else {
                XCTAssertTrue(route.send(.skip))
                XCTAssertTrue(route.send(.resume))
            }
            XCTAssertEqual(route.screen, .stage(9))
            // The gate sits before gameplay. Dismiss, restore or retry.
            for _ in 0..<3 {
                XCTAssertTrue(route.send(.showMap))
                XCTAssertEqual(route.screen, .map)
                XCTAssertEqual(try route.encoded(), before)
                XCTAssertTrue(route.unlocked(8))
                XCTAssertTrue(route.unlocked(9))
                XCTAssertFalse(route.unlocked(10))
                XCTAssertTrue(route.send(.play(9)))
            }
            XCTAssertTrue(route.send(.finish(happyTicks: 100, elapsed: 100, swaps: 1)))
            let afterPurchase = try route.encoded()
            var restored = Journey.load(afterPurchase, validatedStages: stages)
            XCTAssertTrue(restored.send(.skip))
            XCTAssertTrue(restored.send(.resume))
            XCTAssertTrue(restored.send(.showMap))
            XCTAssertEqual(try restored.encoded(), afterPurchase)
            XCTAssertEqual(restored.totalLanterns, original.totalLanterns + 3)
            XCTAssertEqual(restored.current, 10)
            XCTAssertTrue(restored.unlocked(9))
        }
    }

    func testDirectLaunchSettingsDoNotCreateProgress() throws {
        let stages = try StageCatalog.load()
        var route = Journey(validatedStages: stages)
        var options = route.preferences
        options.music = false
        options.relax = true
        XCTAssertTrue(route.send(.change(options)))
        let restored = Journey.load(try route.encoded(), validatedStages: stages)
        XCTAssertFalse(restored.hasSave)
        XCTAssertEqual(restored.preferences, options)
        XCTAssertEqual(restored.totalLanterns, 0)
    }
}
