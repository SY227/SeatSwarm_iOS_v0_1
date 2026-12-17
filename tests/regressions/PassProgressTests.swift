import Foundation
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

    /// INV-140. Freeze the Build 6 sorted-key payload and its FNV checksum independently
    /// of the current encoder. Eight bus stops are complete and no purchase data is saved.
    private var buildSix: Data {
        Data(
            #"""
            {"checksum":"f2ee25019126a9db","progress":{"awards":{"1":3,"2":3,"3":3,"4":3,"5":3,"6":3,"7":3,"8":3},"preferences":{"haptics":true,"hintChoice":false,"music":false,"reduced":true,"relaxChoice":true,"signChoice":"tap","sound":true},"scores":[],"started":true},"version":1}
            """#.utf8)
    }

    private func requiresPass(_ id: Int, _ entitlement: Entitlement) -> Bool {
        EngagementPolicy.requiresPass(
            for: id, daily: false, tour: false, storyFlow: true, entitlement: entitlement, inRoom: false)
    }

    func testINV140BuildSixFreeAccessAndPreferencesSurvive() throws {
        let stages = try StageCatalog.load()
        var route = Journey.load(buildSix, validatedStages: stages)
        XCTAssertEqual(route.current, 9)
        XCTAssertEqual(route.totalLanterns, 24)
        XCTAssertEqual(route.preferences.signs, .tap)
        XCTAssertTrue(route.preferences.reduced && route.preferences.relax)
        XCTAssertFalse(route.preferences.hints || route.preferences.music)
        XCTAssertTrue(route.send(.skip))
        XCTAssertTrue(route.send(.settings))
        XCTAssertTrue(route.send(.back))
        XCTAssertTrue(route.send(.journey))
        for stop in 1...8 {
            XCTAssertTrue(route.send(.play(stop)))
            XCTAssertFalse(requiresPass(stop, .free))
            XCTAssertTrue(route.send(.showMap))
        }
        XCTAssertEqual(try route.encoded(), buildSix)
        let flags = ExperienceFlags(arguments: ["-store"])
        XCTAssertTrue(flags.dailySeat && flags.album)
        let archive = EngagementPolicy(dailySeat: flags.dailySeat)
        XCTAssertTrue(archive.offers(day: 0, today: 349))
        let puzzle = try DailySeat().generate(date: 0)
        XCTAssertFalse(
            EngagementPolicy.requiresPass(
                for: puzzle.stage.id, daily: true, tour: false, storyFlow: true,
                entitlement: .free, inRoom: false))
    }

    func testINV139CancelledFailedAndDeclinedResumePreserveStopNine() throws {
        let stages = try StageCatalog.load()
        let stage = try XCTUnwrap(stages.first { $0.id == 9 })
        var room = State(stage: stage)
        room.advance([.outside])
        let replay = Replay(
            stage: stage, seed: room.seed, tuning: room.tuning, commitGuard: room.commitGuard,
            inputs: [Command(tick: 1, event: .outside)], ticks: room.tick)
        let pause = try RideSnapshot.capture(room, trace: replay)
        let saved = try XCTUnwrap(RideSnapshot.decode(pause).stageID)
        XCTAssertEqual(saved, 9)
        var route = Journey.load(buildSix, validatedStages: stages)
        XCTAssertTrue(route.send(.skip))
        let lost = Entitlement.fullJourney.applying(.revoked)
        for event in [EntitlementEvent.cancelled, .pending, .failed, .unverified, .empty] {
            XCTAssertTrue(route.send(.play(saved)))
            XCTAssertEqual(route.screen, .stage(saved))
            XCTAssertTrue(requiresPass(saved, lost.applying(event)))
            XCTAssertTrue(route.send(.showMap))
            XCTAssertEqual(route.screen, .map)
            XCTAssertEqual(try route.encoded(), buildSix)
        }
        XCTAssertTrue(route.send(.play(saved)))
        XCTAssertFalse(requiresPass(saved, lost.applying(.verified)))
        XCTAssertEqual(try RideSnapshot.decode(pause).restore(stage: stage).room.hash, room.hash)
        XCTAssertEqual(try route.encoded(), buildSix)
    }

    /// A full album stays readable after revocation, including awards from later venues.
    func testINV137RevocationKeepsEarnedAlbumAndStoryStamps() throws {
        let stages = try StageCatalog.load()
        var album = StickerAlbum()
        for stage in stages {
            XCTAssertTrue(album.acceptGold(stage))
            _ = album.collect(State(stage: stage)) { _, _ in ("Saved wish", Data([1, 2])) }
        }
        let data = try PropertyListEncoder().encode(album)
        let stamps = StoryBook.all.map { ["venue": $0.venue.rawValue, "arc": $0.arc.rawValue] }
        let ledger = try PropertyListSerialization.data(
            fromPropertyList: ["stamps": stamps], format: .binary, options: 0)
        let right = Entitlement.fullJourney.applying(.revoked)
        XCTAssertTrue(requiresPass(9, right))
        let restored = try PropertyListDecoder().decode(StickerAlbum.self, from: data)
        let book = try PropertyListDecoder().decode(StoryBook.self, from: ledger)
        XCTAssertEqual(Set(restored.postcardVenues), Set(Venue.allCases))
        XCTAssertEqual(restored.happyRiders, album.happyRiders)
        XCTAssertEqual(restored.wishes, album.wishes)
        XCTAssertEqual(restored.awards, album.awards)
        XCTAssertEqual(restored.awards.count, 48)
        XCTAssertEqual(book.stamps, Set(StoryBook.all))
    }
}
