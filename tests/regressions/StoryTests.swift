import Foundation
import SeatCore
import SeatFlow
import SeatPersonas
import StageIO
import XCTest

final class StoryTests: XCTestCase {
    func testINV94OnlyCampaignSurprisesWithLeadAndAffordableSolution() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.compactMap { StoryVisit($0) }.count, 40)
        for stage in stages {
            let room = State(stage: stage)
            XCTAssertNil(StoryVisit(stage, enabled: false))
            if stage.id <= 8 {
                XCTAssertNil(StoryVisit(stage))
                continue
            }
            let visit = try XCTUnwrap(StoryVisit(stage))
            XCTAssertEqual(visit.returnTick - visit.warningTick, 144)
            XCTAssertTrue((0..<stage.duration).contains(visit.warningTick))
            XCTAssertTrue(room.stage.cast.contains(visit.rider))
            let bytes = try Data(
                contentsOf: URL(fileURLWithPath: String(format: "replays/golden/stages/%02d.json", stage.id)))
            let replay = try JSONDecoder().decode(Replay.self, from: bytes)
            XCTAssertLessThanOrEqual(replay.inputs.count, stage.lanterns.moves + 2)
            var live = room
            var index = 0
            var certified = false
            while !live.ended {
                var inputs = [InputEvent]()
                while index < replay.inputs.count && replay.inputs[index].tick == live.tick + 1 {
                    inputs.append(replay.inputs[index].event)
                    index += 1
                }
                live.advance(inputs)
                if live.tick == visit.warningTick {
                    XCTAssertTrue(visit.warning(at: live.tick))
                    XCTAssertFalse(visit.warning(at: live.tick - 1))
                    XCTAssertTrue(RuleReadout(live).cue?.contains(visit.rider.riderName) == true)
                    if visit.reboarding { XCTAssertNil(live.seating.seat(of: visit.rider)) }
                }
                if live.tick == visit.returnTick {
                    XCTAssertFalse(visit.warning(at: live.tick))
                    let read = RuleReadout(live, selected: visit.rider)
                    XCTAssertTrue(read.lines.contains { !$0.need && $0.glyph == RuleGlyph(visit.wish) })
                    XCTAssertNotNil(live.seating.seat(of: visit.rider))
                    XCTAssertTrue(
                        RuleReadout(live).lines.contains { !$0.need && $0.glyph == RuleGlyph(visit.wish) })
                }
                if live.tick >= visit.returnTick && live.happy { certified = true }
            }
            XCTAssertTrue(certified, "Stage \(stage.id)")
        }
        XCTAssertNil(StoryVisit(try DailySeat().generate(date: 67).stage))
    }

    func testINV97PredicatesMatchActualSeating() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(StoryBook.all.count, 18)
        XCTAssertEqual(Set(StoryBook.all).count, 18)
        for venue in Venue.allCases {
            XCTAssertEqual(StoryBook().goals(in: venue).count, 3)
        }
        for beat in StoryBook.all {
            XCTAssertLessThanOrEqual(beat.text.split(separator: " ").count, 12)
            XCTAssertLessThanOrEqual(beat.route.split(separator: " ").count, 12)
            var room = State(stage: try XCTUnwrap(stages.first { $0.venue == beat.venue }))
            XCTAssertFalse(beat.earned(in: room))
            let actor = try XCTUnwrap(beat.riders.first)
            var found = false
            for slot in room.graph.ids {
                guard let move = room.projected(actor, to: slot) else { continue }
                var sample = room
                sample.advance([.drop(actor, slot)])
                sample.waitTicks(40)
                if beat.earned(in: sample) {
                    found = true
                    XCTAssertEqual(move.seating, sample.seating)
                    break
                }
            }
            // A table or a window can face away during the first and
            // last openings. Try all eight actual boards in the venue.
            for visit in stages where !found && visit.venue == beat.venue {
                room = State(stage: visit)
                for a in room.graph.ids {
                    for b in room.graph.ids where a != b {
                        var sample = room
                        for (person, target) in zip([actor, beat.riders.last ?? .cat], [a, b]) {
                            sample.advance([.drop(person, target)])
                            sample.waitTicks(40)
                        }
                        if beat.earned(in: sample) { found = true; break }
                    }
                    if found { break }
                }
            }
            XCTAssertTrue(found, "No short route for \(beat)")
        }
        XCTAssertEqual(stages.first?.storyBeat, RuleReadout(State(stage: stages[0])).instruction)
        XCTAssertTrue(stages.allSatisfy { $0.storyBeat.split(separator: " ").count <= 8 })
    }

    func testINV98SkippingCannotLoseAnAward() throws {
        let stages = try StageCatalog.load()
        var game = Journey(validatedStages: stages)
        var room = State(stage: stages[0])
        var book = StoryBook()
        XCTAssertTrue(game.send(.skip))
        let owl = try XCTUnwrap(room.seating.seat(of: .owl))
        room.advance([.drop(.duckling, owl)])
        room.waitTicks(30)
        let stamp = try XCTUnwrap(book.collect(room).first)
        XCTAssertTrue(book.collect(room).isEmpty)
        var postcards = 0
        for stage in stages {
            XCTAssertEqual(game.screen, .stage(stage.id))
            XCTAssertTrue(game.send(.finish(happyTicks: 800, elapsed: 800, swaps: 1)))
            guard case .transition(let next) = game.screen else { continue }
            postcards += 1
            var back = game
            XCTAssertTrue(back.send(.back))
            XCTAssertEqual(back.screen, .map)
            XCTAssertEqual(back.totalLanterns, game.totalLanterns)
            XCTAssertTrue(game.send(.skip))
            XCTAssertEqual(game.screen, .stage(next))
            let save = try JSONEncoder().encode(book)
            let restored = try JSONDecoder().decode(StoryBook.self, from: save)
            XCTAssertEqual(restored.stamps, [stamp])
        }
        XCTAssertEqual(postcards, 5)
        XCTAssertTrue(game.send(.skip))
        XCTAssertEqual(game.screen, .menu)
        XCTAssertEqual(book.stamps, [stamp])
    }
}

extension StoryTests {
    func testINV97StoryPersona() throws {
        let stages = try StageCatalog.load()
        var bot = LanternPersona()
        for novice in [true, false] {
            var library = StoryBook()
            var total = 0
            let samples = deep ? 12 : 3
            for seed in 227..<(227 + samples) {
                var trip = StoryBook()
                for stage in stages {
                    _ = bot.play(stage, seed: UInt64(seed), novice: novice) { room in
                        _ = trip.collect(room)
                        _ = library.collect(room)
                    }
                }
                total += trip.stamps.count
            }
            let missing = StoryBook.all.filter { !library.stamps.contains($0) }.map { $0.text }
            let seats = samples * StoryBook.all.count
            print(
                "INV-97 novice=\(novice): \(total)/\(seats) stamps over \(samples) trips. Missing: \(missing)"
            )
            if novice { XCTAssertGreaterThanOrEqual(total * 10, seats * 9) }
            XCTAssertTrue(missing.isEmpty)
        }
    }
}
