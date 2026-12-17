import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class EntitlementTests: XCTestCase {
    /// INV-133, INV-134, INV-135 and INV-138. Enumerate the truth table, including
    /// combinations a normal player cannot request. The only gate is free story entry.
    func testINV133EveryEntryContext() {
        XCTAssertEqual(Entitlement.allCases, [.free, .fullJourney, .preview, .arcade])
        var checks = 0
        var gated = [Int]()
        for right in Entitlement.allCases {
            XCTAssertEqual(right.grantsAccess, right != .free)
            XCTAssertEqual(right.showsStore, right == .free || right == .fullJourney)
            for stop in 1...48 {
                for bits in 0..<16 {
                    let gate = EngagementPolicy.requiresPass(
                        for: stop, daily: bits & 1 != 0, tour: bits & 2 != 0, storyFlow: bits & 4 != 0,
                        entitlement: right, inRoom: bits & 8 != 0)
                    XCTAssertEqual(gate, right == .free && stop >= 9 && bits == 4)
                    if gate { gated.append(stop) }
                    checks += 1
                }
            }
        }
        XCTAssertEqual(gated, Array(9...48))
        XCTAssertEqual(checks, 3072)
        print("INV-133/134/135/138 checked \(checks) entry contexts, \(gated.count) gated.")
    }

    func testINV136EverySupportedArchiveDate() {
        let calendar = EngagementPolicy()
        let lastDay = 1_000_000
        for day in 0...lastDay {
            guard calendar.offers(day: day, today: lastDay) else { return XCTFail("Missing day \(day)") }
            for right in Entitlement.allCases {
                let gated = EngagementPolicy.requiresPass(
                    for: 1000 + day % 3000, daily: true, tour: false, storyFlow: true,
                    entitlement: right, inRoom: false)
                if gated { return XCTFail("Daily Seat gated on day \(day) with \(right)") }
            }
        }
        print("INV-136 checked \(lastDay + 1) dates for each entitlement.")
    }

    /// An account without a pass can still earn a Daily sticker in every family.
    func testINV137FreeDailyAlbum() throws {
        let flags = ExperienceFlags(arguments: [])
        XCTAssertTrue(flags.dailySeat && flags.album)
        let daily = try DailySeat()
        var album = StickerAlbum()
        for day in DailyFamily.allCases.indices {
            let puzzle = try daily.generate(date: day)
            XCTAssertFalse(
                EngagementPolicy.requiresPass(
                    for: puzzle.stage.id, daily: true, tour: false, storyFlow: true,
                    entitlement: .free, inRoom: false))
            var room = State(stage: puzzle.stage)
            for move in puzzle.solution {
                while room.tick + 1 < move.tick { room.advance() }
                room.advance([move.event])
                for _ in 0..<room.tuning.animTicks { room.advance() }
            }
            XCTAssertTrue(album.acceptFamily(puzzle.family, in: room))
        }
        let saved = try PropertyListEncoder().encode(album)
        let restored = try PropertyListDecoder().decode(StickerAlbum.self, from: saved)
        XCTAssertEqual(restored.awards, album.awards)
        XCTAssertEqual(Set(restored.awards.map(\.title)), Set(DailyFamily.allCases.map(\.name)))
    }

    func testINV141OnlyRevocationRemovesOwnership() {
        for event in EntitlementEvent.allCases {
            let owned = Entitlement.fullJourney.applying(event)
            XCTAssertEqual(owned, event == .revoked ? .free : .fullJourney)
            let free = Entitlement.free.applying(event)
            XCTAssertEqual(free, event == .verified ? .fullJourney : .free)
            XCTAssertEqual(Entitlement.arcade.applying(event), .arcade)
            XCTAssertEqual(Entitlement.preview.applying(event), .preview)
        }
        XCTAssertEqual(Entitlement.fullJourney.applying(.empty), .fullJourney)
        XCTAssertEqual(Entitlement.fullJourney.applying(.revoked).applying(.verified), .fullJourney)
    }
}
