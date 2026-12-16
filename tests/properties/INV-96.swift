import Foundation
import SeatCore
import SeatFlow
import SeatPersonas
import StageIO
import XCTest

final class AlbumRouteTests: XCTestCase {
    /// One complete campaign and the first 30 Daily dates. Additional
    /// attempts use the same human-speed policy and start at the room entrance.
    /// Never use the supplied Daily certificate to earn a sticker.
    func testINV96HumanRoutes() throws {
        var album = StickerAlbum()
        var book = StoryBook()
        var player = LanternPersona()
        var prior: State?
        var kinds = Set<String>()
        var attempts = 0
        var goals = Set<DailyFamily>()
        var wins = Set<DailyFamily>()
        func watch(_ room: State) {
            if let before = prior, before.stage.fingerprint == room.stage.fingerprint,
                before.tick < room.tick, !room.lastCommits.isEmpty
            {
                for event in LandingFeel.events(from: before, to: room, chains: true) where event.sweep {
                    _ = album.acceptChain(event.chain.count, in: room)
                }
            }
            prior = room
            _ = album.collect(room) { wish, _ in
                (String(describing: wish), Data([1]))
            }
            _ = book.collect(room)
        }
        func note(_ stage: StageDefinition) {
            for rule in stage.profiles.flatMap({ $0 }) {
                kinds.insert(String(String(describing: rule.preference).prefix { $0 != "(" }))
            }
        }
        let stages = try StageCatalog.load()
        for stage in stages {
            note(stage)
            let bar = try XCTUnwrap(stage.lanterns.bar)
            for seed in 227..<427 {
                attempts += 1
                prior = nil
                let route = player.play(
                    stage, seed: UInt64(seed), novice: false, openingOnly: seed != 227, observe: watch)
                if bar.award(firstHappy: route.firstHappy) == 3 {
                    XCTAssertTrue(album.acceptGold(stage))
                    break
                }
            }
        }
        let daily = try DailySeat()
        for day in 0..<30 {
            let puzzle = try daily.generate(date: day)
            goals.insert(puzzle.family)
            note(puzzle.stage)
            prior = nil
            _ = player.play(puzzle.stage, seed: UInt64(227 + day), novice: false, observe: watch)
            if let room = prior, album.acceptFamily(puzzle.family, in: room) {
                wins.insert(puzzle.family)
            }
        }
        let gold = Venue.allCases.reduce(0) { $0 + album.collectedStops($1).count }
        let sweeps = album.awards.filter { $0.key.hasPrefix("chain-") }.count
        let missing = kinds.subtracting(album.wishes)
        print(
            "INV-96 human: \(attempts) attempts, \(gold) gold, \(sweeps) sweeps, \(book.stamps.count) stamps")
        print("INV-96 human: \(wins.count)/\(goals.count) Daily families, missing wishes \(missing.sorted())")
        XCTAssertEqual(gold, 48)
        XCTAssertEqual(album.happyRiders, Set(Species.allCases))
        XCTAssertEqual(Set(album.postcardVenues), Set(Venue.allCases))
        XCTAssertTrue(missing.isEmpty)
        XCTAssertEqual(goals, wins)
        XCTAssertGreaterThan(sweeps, 0)
        XCTAssertTrue(album.awards.allSatisfy { !$0.route.isEmpty })
    }
}
