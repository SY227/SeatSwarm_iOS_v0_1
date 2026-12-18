import Foundation
import SeatCore
import StageIO
import XCTest

final class WeeklyTests: XCTestCase {
    private func replay(_ puzzle: ValidatedStage) -> State {
        var room = State(stage: puzzle.stage)
        for move in puzzle.solution {
            while room.tick + 1 < move.tick && !room.ended { room.advance() }
            XCTAssertEqual(room.tick + 1, move.tick)
            room.advance([move.event])
            for _ in 0..<room.tuning.animTicks { room.advance() }
            XCTAssertTrue(room.violations().isEmpty, "UTC date \(puzzle.date)")
        }
        XCTAssertTrue(room.happy)
        XCTAssertGreaterThanOrEqual(room.tick, room.stage.lastWaveTick)
        XCTAssertEqual(room.metrics.committed, room.stage.lanterns.moves)
        return room
    }

    func testINV182Archive() throws {
        let deck = try DailySeat()
        var digest: UInt64 = 14695981039346656037
        XCTAssertEqual(WeeklyTheme.firstDate, 351)
        for day in 0..<351 {
            let puzzle = try deck.generate(date: day)
            XCTAssertNil(puzzle.theme)
            XCTAssertTrue(EngagementPolicy().offers(day: day, today: 351))
            digest = (digest ^ puzzle.stage.fingerprint) &* 1099511628211
        }
        // Ordered digest of the 351 published Daily boards on 7049424.
        XCTAssertEqual(digest, 0x64b8c1bc51c46af9)
        XCTAssertThrowsError(try deck.generate(date: -1))
        XCTAssertThrowsError(try deck.generate(date: 1_000_001))
    }

    func testINV182WeeklyReplays() throws {
        let deck = try DailySeat()
        let first = WeeklyTheme.firstDate
        let rotation: [WeeklyTheme] = [.quietCommute, .windowRush, .chainWeaver]
        var covered = [WeeklyTheme: Set<Int>]()
        // 504 dates cover the joint period of 72 cards and three seven-day themes.
        for day in Array(first..<(first + 504)) + [1_000_000] {
            let puzzle = try deck.generate(date: day)
            let theme = try XCTUnwrap(puzzle.theme)
            XCTAssertEqual(theme, rotation[((day - first) / 7) % rotation.count])
            XCTAssertLessThanOrEqual(theme.name.split(separator: " ").count, 12)
            XCTAssertEqual(puzzle.date, day)
            covered[theme, default: []].insert(day % 72)
            let wishes = puzzle.stage.today.flatMap { $0 }
            XCTAssertEqual(wishes.count, 5)
            XCTAssertEqual(wishes.filter { $0.need && $0.preference == theme.preference }.count, 1)
            XCTAssertEqual(puzzle.family, DailySeat.family(date: day))
            XCTAssertEqual(puzzle.stage.venue, try deck.venue(date: day))
            let again = try deck.generate(date: day)
            XCTAssertEqual(puzzle.stage.fingerprint, again.stage.fingerprint)
            XCTAssertEqual(puzzle.solution, again.solution)
            XCTAssertTrue(EngagementPolicy().offers(day: day, today: 1_000_000))
            XCTAssertFalse(
                EngagementPolicy.requiresPass(
                    for: puzzle.stage.id, daily: true, tour: false, storyFlow: true,
                    entitlement: .free, inRoom: false))
            let room = replay(puzzle)
            XCTAssertTrue(room.stage.cast.allSatisfy { room.concern($0) == nil })
        }
        for theme in rotation { XCTAssertEqual(covered[theme]?.count, 72) }
        print("INV-182 replayed every card under each weekly rule and checked free access.")
    }

    func testINV182LocalStamps() throws {
        let previous: [String: Any] = [
            "key": "gold-1", "title": "Golden lantern", "route": "First stop", "symbol": "star.fill",
            "venue": "bus", "stop": 1,
        ]
        let legacy: [String: Any] = [
            "moments": [], "postcards": ["bus"], "stickers": [:], "earned": [previous],
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: legacy, format: .binary, options: 0)
        var album = try PropertyListDecoder().decode(StickerAlbum.self, from: data)
        XCTAssertEqual(album.collectedStops(.bus), [1])
        XCTAssertNil(album.awards.first?.mastery)
        XCTAssertTrue(album.completedDates.isEmpty)
        for (i, venue) in Venue.allCases.enumerated() {
            XCTAssertEqual(album.bestWave(in: venue), 0)
            XCTAssertFalse(album.recordRush(-1, in: venue))
            XCTAssertTrue(album.recordRush(i + 1, in: venue))
            XCTAssertFalse(album.recordRush(i + 1, in: venue))
            XCTAssertFalse(album.recordRush(i, in: venue))
        }
        let deck = try DailySeat()
        let puzzle = try deck.generate(date: 351)
        let next = try deck.generate(date: 3351)
        XCTAssertEqual(puzzle.stage.id, next.stage.id)
        XCTAssertFalse(album.acceptWeekly(puzzle, in: State(stage: puzzle.stage)))
        let room = replay(puzzle)
        XCTAssertFalse(album.acceptWeekly(next, in: room))
        XCTAssertTrue(album.acceptWeekly(puzzle, in: room))
        XCTAssertFalse(album.acceptWeekly(puzzle, in: room))
        XCTAssertTrue(album.acceptWeekly(next, in: replay(next)))
        XCTAssertTrue(album.acceptMastery(.par, in: room))
        XCTAssertFalse(album.acceptMastery(.par, in: room))
        XCTAssertFalse(album.acceptMastery(.remix, in: room))
        let bytes = try PropertyListEncoder().encode(album)
        let restored = try PropertyListDecoder().decode(StickerAlbum.self, from: bytes)
        XCTAssertEqual(restored.awards, album.awards)
        XCTAssertEqual(restored.awards.last?.mastery, .par)
        XCTAssertEqual(restored.completedDates, [351, 3351])
        var stickers = restored.awards.map(StickerAlbum.JourneySticker.award)
        for (i, venue) in Venue.allCases.enumerated() {
            stickers.append(.rush(venue, i + 1))
        }
        stickers += [.weekly(3351), .weekly(351)]
        XCTAssertEqual(restored.journeyStickers, stickers)
        XCTAssertEqual(StickerAlbum().journeyStickers, [])
        for (i, venue) in Venue.allCases.enumerated() {
            XCTAssertEqual(restored.bestWave(in: venue), i + 1)
        }
    }
}
