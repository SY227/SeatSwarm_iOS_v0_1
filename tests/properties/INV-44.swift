import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class RuleReadoutTests: XCTestCase {
    func testINV44SignTruthAndINV54LivePips() throws {
        var rng = RNG(seed: 407)
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, StageFixtures.expectedCount)
        for stage in stages {
            for guardOn in flags {
                var room = State(stage: stage, commitGuard: guardOn)
                for tick in 0..<(deep ? 600 : 90) {
                    let rider = stage.cast[rng.next(stage.cast.count)]
                    let target = stage.graph.ids[rng.next(stage.graph.count)]
                    if tick.isMultiple(of: 37) {
                        room.advance([.drop(rider, target)])
                    } else if tick.isMultiple(of: 61) {
                        room.advance([.undo])
                    } else {
                        room.advance()
                    }
                    let view = RuleReadout(room)
                    let seated = stage.cast.filter { room.seating.seat(of: $0) != nil }
                    var expected = [Bool]()
                    for who in seated {
                        let must = room.rules(who).filter(\.need)
                        let facts = must.map { room.satisfied($0.preference, for: who) }
                        let shown = view.signs(for: who, mode: .always)
                        XCTAssertEqual(shown.count, must.count)
                        expected.append(facts.allSatisfy { $0 })
                        let moving = room.swaps.contains { $0.move.touches(who) }
                        for (line, met) in zip(shown, facts) {
                            let truth: RuleStatus = moving ? .pending : (met ? .satisfied : .violated)
                            XCTAssertEqual(line.status, truth)
                            XCTAssertFalse(line.preview)
                        }
                    }
                    XCTAssertEqual(view.happy, expected.filter { $0 }.count)
                    XCTAssertEqual(view.pips, expected)
                    XCTAssertEqual(view.allHappy, !expected.contains(false))
                }
            }
        }
    }

    func testINV45CompleteSymbolAndSpokenCoverage() {
        let preferences: [Preference] = [
            .near(.parentDuck), .near(.duckling), .avoid(.skunk), .company, .nearGroup, .alone,
            .faceTravel, .quiet, .likesNoise, .window, .openView, .sightline, .clearSightline,
            .sheltered, .freshAir, .bakery, .scenery(.landmark), .scenery(.nature), .scenery(.water),
            .scenery(.street), .scenery(.tunnel), .scenery(.wall), .scenery(.screen), .scenery(.stage),
        ]
        for preference in preferences {
            let mark = RuleGlyph(preference)
            XCTAssertFalse(mark.phrase(in: .theater).isEmpty)
            XCTAssertFalse(mark.phrase(in: .concert).isEmpty)
        }
        XCTAssertEqual(RuleGlyph(.near(.parentDuck)).partner, .parentDuck)
        XCTAssertEqual(RuleGlyph(.avoid(.skunk)).partner, .skunk)
        XCTAssertEqual(RuleGlyph(.near(.parentDuck)).phrase(in: .bus), "Wants to sit with Mum")
        XCTAssertEqual(RuleGlyph(.avoid(.skunk)).phrase(in: .bus), "Not next to Skunk")
        XCTAssertNotEqual(RuleGlyph(.near(.skunk)), RuleGlyph(.avoid(.skunk)))
    }

    func testINV47VisibilityAndProjectionNeverInfluenceReplay() throws {
        for stage in try StageCatalog.load() {
            let rider = try XCTUnwrap(stage.cast.first)
            let target = try XCTUnwrap(stage.graph.ids.first { stage.initial[$0.raw] != rider })
            let move = InputEvent.drop(rider, target)
            let replay = Replay(
                stage: stage, seed: 311, tuning: Tuning(), commitGuard: false,
                inputs: [Command(tick: 1, event: move)], ticks: 32)
            let baseline = replay.hashes(stage: stage)
            XCTAssertEqual(baseline.count, replay.ticks)
            var room = State(stage: stage, seed: 311, commitGuard: false)
            for (i, fingerprint) in baseline.enumerated() {
                room.advance(i == 0 ? [move] : [])
                let note = RuleReadout(room, selected: rider, target: target)
                for mode in SignMode.allCases {
                    let shown = note.signs(for: rider, mode: mode)
                    if mode == .off { XCTAssertTrue(shown.isEmpty) }
                    for scale in [15, 30, 35] {
                        let anchor = SignAnchor(x: 170, foot: 200, height: scale + 26, count: shown.count)
                        _ = SignLayout.place([anchor], width: 440, height: 308, size: 22)
                    }
                }
                XCTAssertEqual(room.hash, fingerprint)
            }
        }
    }

    func testINV48AndINV58HoverMatchesTheActualCommit() throws {
        var comparisons = 0
        for stage in try StageCatalog.load() {
            for guardOn in flags {
                var room = State(stage: stage, commitGuard: guardOn)
                guard let rider = stage.cast.first(where: { !candidates(room, moving: $0).isEmpty }),
                    let target = candidates(room, moving: rider).first
                else { continue }
                let preview = RuleReadout(room, selected: rider, target: target)
                XCTAssertTrue(preview.lines.allSatisfy(\.preview))
                room.advance([.drop(rider, target)])
                room.waitTicks(room.tuning.animTicks)
                XCTAssertEqual(room.seating.seat(of: rider), target)
                let result = RuleReadout(room)
                XCTAssertEqual(preview.previewHappy, result.happy)
                XCTAssertEqual(preview.satisfiedMask, RuleReadout(State(stage: stage)).satisfiedMask)
                for who in stage.cast {
                    XCTAssertEqual(
                        preview.signs(for: who, mode: .always).map(\.status),
                        result.signs(for: who, mode: .always).map(\.status))
                }
                comparisons += 1
            }
        }
        XCTAssertGreaterThanOrEqual(comparisons, StageFixtures.expectedCount)
    }

    func testINV53NotesMatchOrderedRulesAndToday() throws {
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            let today = RuleReadout(room)
            XCTAssertTrue(today.name.hasPrefix("Today at "))
            XCTAssertFalse(today.lines.isEmpty)
            XCTAssertNil(today.selected)
            for who in stage.cast {
                let view = RuleReadout(room, selected: who)
                let rules = room.rules(who)
                let ordered = rules.filter(\.need) + rules.filter { !$0.need }
                XCTAssertEqual(view.lines.map(\.need), ordered.map(\.need))
                XCTAssertEqual(view.lines.map(\.glyph), ordered.map { RuleGlyph($0.preference) })
                XCTAssertFalse(view.name.isEmpty)
                XCTAssertFalse(view.role.isEmpty)
                for line in view.lines {
                    XCTAssertEqual(line.text.contains("(bonus)"), !line.need)
                    XCTAssertTrue(view.spoken.contains(line.spoken))
                }
                XCTAssertEqual(view.signs(for: who, mode: .tap), view.lines.filter(\.need))
                XCTAssertTrue(today.signs(for: who, mode: .tap).isEmpty)
            }
        }
    }
}
