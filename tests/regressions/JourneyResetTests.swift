import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class JourneyResetTests: XCTestCase {
    private func started() throws -> Journey {
        let stages = try StageCatalog.load()
        var journey = Journey(validatedStages: stages)
        var options = Preferences()
        options.music = false
        options.sound = false
        options.haptics = false
        options.hints = false
        options.relax = true
        options.reduced = true
        options.signs = .tap
        XCTAssertTrue(journey.send(.change(options)))
        XCTAssertTrue(journey.send(.skip))
        for stop in stages.prefix(8) {
            XCTAssertTrue(journey.send(.finish(happyTicks: stop.duration, elapsed: stop.duration, swaps: 1)))
        }
        XCTAssertTrue(journey.send(.back))
        XCTAssertTrue(journey.send(.back))
        return journey
    }

    func testINV211ContinueAndCancelPreserveTheWholeSave() throws {
        var journey = try started()
        XCTAssertEqual(journey.current, 9)
        XCTAssertEqual(journey.resumeStop(paused: 2), 2)
        XCTAssertEqual(journey.resumeStop(paused: 10), 9)
        XCTAssertEqual(journey.resumeStop(paused: nil), 9)
        let original = try journey.encoded()
        var choice = DiscardConfirmation()
        choice.ask()
        choice.keep()
        if choice.confirm() { journey.resetProgress() }
        XCTAssertEqual(try journey.encoded(), original)
        XCTAssertTrue(journey.send(.resume))
        XCTAssertEqual(journey.screen, .stage(9))
    }

    func testINV211ResetRetainsPreferencesAndPassBoundary() throws {
        let stages = try StageCatalog.load()
        for entitlement in [Entitlement.free, .fullJourney] {
            func gated(_ stop: Int) -> Bool {
                EngagementPolicy.requiresPass(
                    for: stop, daily: false, tour: false, storyFlow: true,
                    entitlement: entitlement, inRoom: false)
            }
            var journey = try started()
            let options = journey.preferences
            let gatedBefore = gated(journey.current)
            XCTAssertEqual(gatedBefore, entitlement == .free)
            XCTAssertEqual(journey.completed, 8)
            XCTAssertEqual(journey.totalLanterns, 24)
            journey.resetProgress()
            XCTAssertEqual(journey.screen, .menu)
            XCTAssertFalse(journey.hasSave)
            XCTAssertEqual(journey.completed, 0)
            XCTAssertEqual(journey.totalLanterns, 0)
            XCTAssertEqual(journey.lastAward, 0)
            XCTAssertEqual(journey.current, 1)
            XCTAssertNil(journey.resumeStop(paused: 1))
            XCTAssertFalse(journey.unlocked(9))
            XCTAssertEqual(gated(9), gatedBefore)
            XCTAssertFalse(gated(1))
            let clean = try journey.encoded()
            let loaded = Journey.load(clean, validatedStages: stages)
            XCTAssertEqual(loaded.preferences, options)
            XCTAssertEqual(try loaded.encoded(), clean)
            XCTAssertFalse(loaded.hasSave)
            XCTAssertFalse(journey.send(.resume))
            XCTAssertTrue(journey.send(.begin))
            XCTAssertEqual(journey.screen, .stage(1))
        }
    }

    func testINV211LegacyScoresResetWithoutChangingFormat() throws {
        let stages = try StageCatalog.load()
        var legacy = Journey(stages: stages)
        for event in [FlowEvent.skip, .journey, .play(1), .complete(happyTicks: 1)] {
            XCTAssertTrue(legacy.send(event))
        }
        XCTAssertEqual(legacy.completed, 1)
        legacy.resetProgress()
        XCTAssertEqual(try legacy.encoded(), try Journey(stages: stages).encoded())
    }
}
