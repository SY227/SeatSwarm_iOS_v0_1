import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class LandingFeelTests: XCTestCase {
    func testINV82EveryReleaseHasOneResult() throws {
        let stages = try StageCatalog.load()
        for stage in stages {
            let s = State(stage: stage)
            for who in stage.cast {
                let origin = try XCTUnwrap(s.seating.seat(of: who))
                XCTAssertEqual(SeatRelease(origin: origin, target: nil), .outside)
                for dest in s.graph.ids {
                    XCTAssertEqual(
                        SeatRelease(origin: origin, target: dest), dest == origin ? .cancel : .land(dest))
                }
            }
        }
    }

    func testINV90FirstAppearanceAndIdleBoundary() throws {
        var book = GlyphLesson()
        let stages = try StageCatalog.load()
        var known = Set<RuleGlyph>()
        var shown = Set<RuleGlyph>()
        for stage in stages {
            let s = State(stage: stage)
            let hash = s.hash
            book.begin(s)
            for who in stage.cast {
                for rule in s.rules(who) where rule.need { known.insert(RuleGlyph(rule.preference)) }
            }
            for item in book.pending {
                XCTAssertTrue(shown.insert(item.glyph).inserted)
                let plan = item.example(in: s)
                if stage.isTutorial {
                    let partner: Species = item.rider == .duckling ? .owl : .duckling
                    XCTAssertEqual(plan, s.seating.seat(of: partner))
                }
                if let to = plan {
                    XCTAssertNotEqual(s.seating.seat(of: item.rider), to)
                    let future = try XCTUnwrap(s.projected(item.rider, to: to))
                    XCTAssertTrue(future.satisfied(item.wish, for: item.rider))
                }
            }
            XCTAssertEqual(shown, known)
            XCTAssertTrue(book.demonstrations(idle: 4 * Ride.hz - 1).isEmpty)
            let count = book.pending.count
            XCTAssertEqual(book.demonstrations(idle: 4 * Ride.hz).count, count)
            XCTAssertTrue(book.demonstrations(idle: 6 * Ride.hz).isEmpty)
            XCTAssertEqual(hash, s.hash)
        }
    }

    func testINV92And93OnlyCommitsCanCascade() throws {
        let stages = try StageCatalog.load()
        var bursts = 0
        for stage in stages {
            var s = State(stage: stage)
            let first = s
            XCTAssertTrue(LandingFeel.events(from: s, to: s, chains: true).isEmpty)
            // Use the shipped opening moves, including the four-move rooms.
            // Re-solving all 48 rooms for each mutation obscures feedback cost.
            let file = String(format: "replays/golden/stages/%02d.json", stage.id)
            let data = try Data(contentsOf: StageFixtures.root.appendingPathComponent(file))
            let recording = try JSONDecoder().decode(Replay.self, from: data)
            let firstChange = StageFixtures.boundaries(stage).dropFirst().first ?? stage.duration
            for command in recording.inputs where command.tick < firstChange {
                guard case .drop(let rider, let destination) = command.event else {
                    return XCTFail("Unrecognized witness at stop \(stage.id)")
                }
                let start = s
                s.advance([command.event])
                XCTAssertTrue(LandingFeel.events(from: start, to: s, chains: true).isEmpty)
                for _ in 0..<s.tuning.animTicks { s.advance() }
                let hash = s.hash
                let score = s.score
                let effects = LandingFeel.events(from: start, to: s, chains: true)
                XCTAssertEqual(effects.count, 1)
                let effect = try XCTUnwrap(effects.first)
                XCTAssertEqual(effect.move.mover, rider)
                XCTAssertEqual(effect.move.to, destination)
                XCTAssertEqual(effect.stampMS, 0)
                let joined = stage.cast.filter { rider in
                    let needs = s.rules(rider).filter(\.need)
                    return needs.contains { !start.satisfied($0.preference, for: rider) }
                        && needs.allSatisfy { s.satisfied($0.preference, for: rider) }
                }
                XCTAssertEqual(effect.chain, stage.id > 4 && joined.count >= 2 ? joined : [])
                XCTAssertEqual(effect.sweep, effect.chain.count >= 3)
                if !effect.chain.isEmpty { bursts += 1 }
                let plain = LandingFeel.events(from: start, to: s, chains: false)
                XCTAssertTrue(try XCTUnwrap(plain.first).chain.isEmpty)
                XCTAssertEqual(s.hash, hash)
                XCTAssertEqual(s.score, score)
            }
            XCTAssertEqual(first.metrics.committed, 0)
        }
        XCTAssertGreaterThan(bursts, 0)
    }
}
