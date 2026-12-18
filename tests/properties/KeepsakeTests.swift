import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class KeepsakeTests: XCTestCase {
    /// Exercise the ledger with ordinary drops on the opening bus. The
    /// player may skip every transition without losing a single object.
    func testINV186EarnAfterLandingAndCarryAcrossVenues() throws {
        let stages = try StageCatalog.load()
        let first = try XCTUnwrap(stages.first)
        var room = State(stage: first, commitGuard: false)
        var book = StoryBook()
        let exchanges: [(Species, Species, Keepsake)] = [
            (.dog, .cat, .collarLantern),
            (.cat, .parrot, .sharedRibbon),
            (.duckling, .owl, .paperBoat),
        ]
        var expected = [Keepsake]()
        XCTAssertTrue(book.collect(room).isEmpty)
        for (rider, partner, item) in exchanges {
            let target = try XCTUnwrap(room.seating.seat(of: partner))
            room.advance([.drop(rider, target)])
            XCTAssertFalse(room.swaps.isEmpty)
            XCTAssertTrue(book.collect(room).isEmpty)
            XCTAssertEqual(book.keepsakes, expected)
            room.waitTicks(Ride.animTicks + Ride.seatGraceTicks)
            let before = room.hash
            XCTAssertEqual(book.collect(room), [ArcBeat(.bus, item.arc)])
            XCTAssertTrue(book.collect(room).isEmpty)
            XCTAssertEqual(before, room.hash)
            expected.append(item)
            let saved = try PropertyListEncoder().encode(book)
            book = try PropertyListDecoder().decode(StoryBook.self, from: saved)
            XCTAssertEqual(book.keepsakes, expected)
            XCTAssertEqual(book.keepsakes(in: .bus), expected)
        }
        XCTAssertTrue(room.happy)
        for stop in stages.dropFirst() {
            XCTAssertTrue(book.collect(State(stage: stop)).isEmpty)
            XCTAssertEqual(book.keepsakes, Keepsake.allCases)
            if stop.venue != .bus { XCTAssertTrue(book.keepsakes(in: stop.venue).isEmpty) }
        }
    }

    /// Read a binary property list in the original v1 shape. The source
    /// deliberately predates the Swift descriptors, ordering and copy.
    private func legacy(_ stamps: [ArcBeat]) throws -> StoryBook {
        let entries = stamps.map { ["arc": $0.arc.rawValue, "venue": $0.venue.rawValue] }
        let data = try PropertyListSerialization.data(
            fromPropertyList: ["stamps": entries], format: .binary, options: 0)
        return try PropertyListDecoder().decode(StoryBook.self, from: data)
    }

    func testINV186LegacyOrderPartialStampsAndCaptionLimits() throws {
        XCTAssertEqual(Keepsake.allCases.map(\.arc), Arc.allCases)
        XCTAssertEqual(Keepsake.allCases.count, 3)
        var lines = Set<String>()
        let complete = try legacy(Array(StoryBook.all.reversed()))
        XCTAssertEqual(complete.stamps, Set(StoryBook.all))
        XCTAssertEqual(complete.keepsakes, Keepsake.allCases)
        for venue in Venue.allCases {
            let goals = complete.goals(in: venue)
            for mask in 0..<(1 << goals.count) {
                let found = goals.indices.filter { mask & (1 << $0) != 0 }
                let expected = found.map { Keepsake.allCases[$0] }
                let partial = try legacy(found.reversed().map { goals[$0] })
                XCTAssertEqual(partial.keepsakes, expected)
                XCTAssertEqual(partial.keepsakes(in: venue), expected)
                for other in Venue.allCases where other != venue {
                    XCTAssertTrue(partial.keepsakes(in: other).isEmpty)
                }
            }
            let epilogue = try XCTUnwrap(complete.epilogue(in: venue))
            for item in complete.keepsakes(in: venue) {
                let beat = ArcBeat(venue, item.arc)
                let message = item.postcard(in: venue)
                XCTAssertTrue(lines.insert(message).inserted)
                for line in [message, item.name, beat.text, beat.route, epilogue] {
                    XCTAssertTrue((1...12).contains(line.split(separator: " ").count), line)
                }
            }
        }
        XCTAssertEqual(lines.count, 18)
        print("INV-186 verified 18 postcards, 48 partial ledgers and all three keepsakes.")
    }

    func testINV186LegacyAlbumPreservesOriginalArtworkAndProgress() throws {
        let art = Data([22, 7, 51])
        let v1: [String: Any] = [
            "moments": [["rider": 7, "venue": "bus", "stop": "A Place Together", "seat": 8]],
            "postcards": ["bus", "cafe"],
            "stickers": ["company": ["name": "A neighbour", "icon": art]],
        ]
        let bytes = try PropertyListSerialization.data(fromPropertyList: v1, format: .binary, options: 0)
        var album = try PropertyListDecoder().decode(StickerAlbum.self, from: bytes)
        XCTAssertTrue(album.awards.isEmpty)
        XCTAssertTrue(album.completedDates.isEmpty)
        XCTAssertTrue(album.recordRush(2, in: .bus))
        let latest = try PropertyListEncoder().encode(album)
        let restored = try PropertyListDecoder().decode(StickerAlbum.self, from: latest)
        XCTAssertEqual(restored.firstRider, .dog)
        XCTAssertEqual(restored.postcardVenues, [.bus, .cafe])
        XCTAssertEqual(restored.stickerData("company"), art)
        XCTAssertEqual(restored.bestWave(in: .bus), 2)
    }
}
