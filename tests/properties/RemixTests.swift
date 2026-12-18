import Foundation
import SeatCore
import SeatFlow
import SeatPersonas
import StageIO
import XCTest

final class RemixTests: XCTestCase {
    func testINV181SwarmSolvesEveryVenueAndReplaysEveryFinish() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.map(\.id), Array(1...48))
        XCTAssertTrue(stages.allSatisfy { $0.remix == nil })
        var seen = Set<Int>()
        for venue in Venue.allCases {
            let made = StageCatalog.verifiedRemix(venue: venue, stages: stages)
            let puzzle = try XCTUnwrap(made, venue.rawValue)
            XCTAssertEqual(puzzle.rule, VenueRemix(venue))
            XCTAssertEqual(puzzle.stage.remix, puzzle.rule)
            XCTAssertTrue(seen.insert(puzzle.stage.id).inserted)
            XCTAssertTrue((901...906).contains(puzzle.stage.id))
            XCTAssertNil(puzzle.stage.lanterns.bar)
            XCTAssertEqual(puzzle.stage.target, 100)
            XCTAssertLessThanOrEqual(puzzle.rule.instruction.split(separator: " ").count, 12)
            XCTAssertTrue(try RideRules.wasSettled(puzzle.replay, stage: puzzle.stage))
            let repeatPuzzle = try XCTUnwrap(
                StageCatalog.verifiedRemix(venue: venue, stages: Array(stages.reversed())))
            XCTAssertEqual(puzzle.stage.fingerprint, repeatPuzzle.stage.fingerprint)
            XCTAssertEqual(puzzle.commands, repeatPuzzle.commands)
            var digest: UInt64 = 14695981039346656037
            for seed in UInt64(227)..<247 {
                let value = try RemixSwarm.play(puzzle, seed: seed)
                digest = (digest ^ value) &* 1099511628211
            }
            print("INV-181 Remix \(venue.rawValue) 20/20 solved 0 soft-locks digest \(digest)")
        }
        XCTAssertEqual(seen.count, 6)
    }

    func testINV181EveryCueChangesARealPreference() throws {
        let campaign = try StageCatalog.load()
        for venue in Venue.allCases {
            let puzzle = try XCTUnwrap(StageCatalog.verifiedRemix(venue: venue, stages: campaign))
            let stage = puzzle.stage
            var before = State(stage: stage, commitGuard: false)
            XCTAssertFalse(before.happy)
            var disruptions = 0
            var warnings = 0
            let final = try puzzle.replay.reconstructed(stage: stage) { room in
                if room.upcoming?.at == room.tick + Ride.telegraphTicks {
                    XCTAssertNotNil(room.upcomingCue)
                    warnings += 1
                }
                if room.disruption {
                    disruptions += 1
                    XCTAssertTrue(before.happy)
                    XCTAssertFalse(room.happy)
                    XCTAssertEqual(before.metrics.committed, room.metrics.committed)
                    XCTAssertTrue(room.violations().isEmpty)
                    switch venue {
                    case .bus:
                        XCTAssertEqual(room.event, .expressStop)
                        XCTAssertEqual(room.tick * 2, stage.duration)
                        XCTAssertEqual(before.seating.seat(of: .dog), room.seating.seat(of: .skunk))
                        XCTAssertEqual(before.seating.seat(of: .skunk), room.seating.seat(of: .dog))
                    case .cafe:
                        XCTAssertEqual(room.event, .rushCounter)
                        for (a, b) in [(0, 2), (4, 6)] {
                            let x = SeatID(a), y = SeatID(b)
                            XCTAssertEqual(before.seating.occupant(x), room.seating.occupant(y))
                            XCTAssertEqual(before.seating.occupant(y), room.seating.occupant(x))
                        }
                        XCTAssertFalse(room.satisfied(.bakery, for: .parrot))
                    case .theater:
                        XCTAssertLessThan(room.exterior.light, before.exterior.light)
                        XCTAssertFalse(room.satisfied(.quiet, for: .owl))
                    case .wedding:
                        XCTAssertEqual(room.exterior.cue, .flowers)
                        XCTAssertFalse(room.satisfied(.openView, for: .duckling))
                        XCTAssertFalse(room.satisfied(.openView, for: .parentDuck))
                    case .ferry:
                        XCTAssertEqual(before.exterior.side, .left)
                        XCTAssertEqual(room.exterior.side, .right)
                        XCTAssertFalse(room.satisfied(.openView, for: .cat))
                        XCTAssertFalse(room.satisfied(.openView, for: .dog))
                    case .concert:
                        XCTAssertEqual(room.exterior.cue, .band)
                        XCTAssertEqual(room.noisyRow, disruptions - 1)
                        XCTAssertFalse(room.satisfied(.openView, for: .cat))
                    }
                }
                before = room
            }
            XCTAssertEqual(disruptions, venue == .concert ? 2 : 1)
            XCTAssertEqual(warnings, disruptions)
            XCTAssertTrue(RideRules.allContent(final))
            XCTAssertEqual(final.metrics.committed, puzzle.commands.count)
            XCTAssertEqual(MoveReceipt(final).par, puzzle.commands.count)
            XCTAssertEqual(
                MasteryStamp.earned(in: final, finished: true, undos: 0, earnedRipple: false), [.par, .remix])
            XCTAssertEqual(
                MasteryStamp.earned(in: final, finished: true, undos: 1, earnedRipple: false), [.remix])
            if venue == .wedding {
                let pair = try [Species.duckling, .parentDuck].map {
                    try XCTUnwrap(final.seating.seat(of: $0))
                }
                XCTAssertEqual(Set(pair), Set([SeatID(0), SeatID(1)]))
            }
            for who in stage.cast {
                for to in stage.graph.ids where final.seating.seat(of: who) != to {
                    XCTAssertTrue(final.canMove(who, to: to))
                }
            }
        }
    }

    func testINV181RejectsMissingDuplicateAndUncheckedRooms() throws {
        let stages = try StageCatalog.load()
        for venue in Venue.allCases {
            XCTAssertNil(StageCatalog.verifiedRemix(venue: venue, stages: []))
            XCTAssertNil(StageCatalog.verifiedRemix(venue: venue, stages: stages + stages))
        }
        let file = URL(fileURLWithPath: "content/stages/bus/08.json")
        var data = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        for change in [Change.expressStop, .rushCounter] {
            data["events"] = [["at": Ride.perCharTicks, "change": change.rawValue]]
            let bytes = try JSONSerialization.data(withJSONObject: data)
            XCTAssertThrowsError(try StageCatalog.decode(bytes)) { error in
                XCTAssertEqual(error as? StageError, .invalidEvent)
            }
        }
        // Eight riders cannot all sit alone on six benches. A valid file
        // with no solution cannot use the verified constructor as a shortcut.
        data["rules"] = Array(repeating: ["alone!"], count: 8)
        data["today"] = Array(repeating: [String](), count: 8)
        data["events"] = []
        data.removeValue(forKey: "lanterns")
        let unsolvable = try StageCatalog.decode(JSONSerialization.data(withJSONObject: data))
        XCTAssertNil(StageCatalog.verifiedRemix(venue: .bus, stages: [unsolvable]))
    }
}
