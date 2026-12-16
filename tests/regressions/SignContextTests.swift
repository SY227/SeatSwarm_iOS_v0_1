import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class SignContextTests: XCTestCase {
    func testTutorialDoesNotRepeatTheSameWishInItalic() throws {
        let tutorial = try XCTUnwrap(StageCatalog.load().first { $0.isTutorial })
        let room = State(stage: tutorial)
        let selected = RuleReadout(room, selected: .duckling)
        XCTAssertEqual(selected.lines.first?.text, "Wants to sit with Mum")
        XCTAssertNil(selected.cue)
        let together = try XCTUnwrap(
            room.graph.ids.compactMap { room.projected(.duckling, to: $0) }.first {
                $0.satisfied(.near(.parentDuck), for: .duckling)
            })
        XCTAssertEqual(RuleReadout(together).lines.first?.status, .satisfied)
    }

    func testTodayOnlyTracksRequestsThatExistForThisRoom() throws {
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            let twist = try XCTUnwrap(RuleReadout(room).lines.first)
            let needs = stage.cast.flatMap { who in
                room.rules(who).filter { $0.need && RuleGlyph($0.preference) == twist.glyph }
                    .map { room.satisfied($0.preference, for: who) }
            }
            XCTAssertFalse(needs.isEmpty, "Stop \(stage.id)")
            XCTAssertEqual(twist.status, needs.contains(false) ? .violated : .satisfied)
        }
    }

    func testRetargetingDuringTheConfirmWindowUsesTheNewForecast() throws {
        var room = State(commitGuard: false)
        let (who, first, next) = try firstPair(room)
        room.advance([.drop(who, first)])
        let queued = RuleReadout(room, selected: who)
        XCTAssertTrue(queued.lines.allSatisfy { $0.status == .pending })
        let hovering = RuleReadout(room, selected: who, target: next, inFlight: true)
        XCTAssertTrue(hovering.lines.allSatisfy { $0.preview && $0.status != .pending })
        room.advance([.retarget(who, next)])
        room.waitTicks(room.tuning.animTicks - 1)
        XCTAssertEqual(room.seating.seat(of: who), next)
        let result = RuleReadout(room)
        XCTAssertEqual(hovering.previewHappy, result.happy)
        for rider in room.stage.cast {
            let shown = hovering.signs(for: rider, mode: .always)
            XCTAssertEqual(shown.map(\.status), result.signs(for: rider, mode: .always).map(\.status))
        }
    }

    func testDepartedRiderDropsOutOfTheTicketUntilReboarding() throws {
        let stage = try XCTUnwrap(
            StageCatalog.load().first { stage in
                stage.events.contains { $0.change.isTransit }
            })
        var room = State(stage: stage)
        var absent = false
        for event in stage.events where event.change.isTransit {
            room.waitTicks(event.at - room.tick)
            let who = try XCTUnwrap(event.change.rider)
            let reading = RuleReadout(room, selected: who)
            let seated = stage.cast.filter { room.seating.seat(of: $0) != nil }
            XCTAssertEqual(reading.pips.count, seated.count)
            if !seated.contains(who) {
                absent = true
                XCTAssertTrue(reading.lines.allSatisfy { $0.status == .pending })
            } else {
                XCTAssertFalse(reading.lines.contains { $0.status == .pending })
            }
        }
        XCTAssertTrue(absent)
    }

    func testINV45NewPreferencesCannotFallThroughTheIconSwitch() throws {
        let source = try String(
            contentsOf: StageFixtures.root.appendingPathComponent("flow/RuleReadout.swift"),
            encoding: .utf8)
        let first = try XCTUnwrap(source.range(of: "switch preference {"))
        let tail = source[first.upperBound...]
        let end = try XCTUnwrap(tail.firstIndex(of: "}"))
        XCTAssertFalse(tail[..<end].contains("default:"))
    }
}
