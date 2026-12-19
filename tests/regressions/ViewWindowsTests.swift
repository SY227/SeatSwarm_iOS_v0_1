import SeatCore
@testable import SeatFlow
import StageIO
import XCTest

final class ViewWindowsTests: XCTestCase {
    func testINV208StopFourLinksTheWindowToItsCurrentSide() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 4 })
        var room = State(stage: stage)
        let expected = ["Landmark on the top side", "Sunlight on the bottom side", "Water on the top side"]
        for (index, segment) in stage.timeline.enumerated() {
            while room.tick < segment.at { room.advance() }
            let note = RuleReadout(room, selected: .cat)
            XCTAssertEqual(note.role, "Sightseer")
            XCTAssertEqual(note.cue, expected[index])
            XCTAssertEqual(
                note.spokenSign, "Cat, Sightseer. Wants the window facing the view. " + expected[index] + ".")
            XCTAssertTrue(note.lines.contains { $0.text == "Wants the window facing the view" })
            XCTAssertTrue(RuleReadout(room).lines.contains { $0.text == "Seat Cat by the view-side windows" })
            var list = PeekList()
            list.refresh(room, reading: RuleReadout(room), dragging: false)
            XCTAssertEqual(list.rows.first { $0.rider == .cat }?.text, "View-side window")
            XCTAssertTrue(
                RuleReadout(room, selected: .owl).lines.contains { $0.text == "Window seat, please" })
        }
    }

    func testINV208HighlightsFollowTheEvaluatorAcrossTheCampaign() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        var snapshots = 0
        var comparisons = 0
        for stage in stages where ViewWindows.hasView(in: stage) {
            var room = State(stage: stage, commitGuard: false)
            for scene in stage.timeline {
                while room.tick < scene.at && !room.ended { room.advance() }
                XCTAssertEqual(scene, room.exterior)
                let original = room.hash
                for rider in stage.cast {
                    guard let wish = ViewWindows.preference(in: room, for: rider) else { continue }
                    snapshots += 1
                    let note = RuleReadout(room, selected: rider)
                    let cue = try XCTUnwrap(note.cue)
                    XCTAssertTrue(cue.contains("side"), "Stop \(stage.id), tick \(scene.at)")
                    guard let seat = room.seating.seat(of: rider) else { continue }
                    for id in stage.graph.ids {
                        let board = seat == id ? room : try XCTUnwrap(room.projected(rider, to: id))
                        let expected = board.satisfied(wish, for: rider)
                        XCTAssertEqual(
                            ViewWindows.qualifies(id, for: wish, in: room), expected,
                            "Stop \(stage.id), tick \(scene.at), seat \(id.raw)")
                        comparisons += 1
                    }
                }
                XCTAssertEqual(room.hash, original)
            }
        }
        XCTAssertGreaterThan(comparisons, 1000)
        print("INV-208 verified \(comparisons) seats across \(snapshots) rider and scenery combinations.")
    }

    func testINV209TallDogOnlyWhereRulesCheckTheSeatInFront() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        var relevant = 0
        for stage in stages {
            let room = State(stage: stage)
            let applies = stage.cast.contains { who in
                room.rules(who).contains { $0.preference == .sightline || $0.preference == .clearSightline }
            }
            let note = RuleReadout(room, selected: .dog)
            let tall = note.cue?.contains("Tall · blocks the view behind") == true
            XCTAssertEqual(tall, applies, "Stop \(stage.id)")
            XCTAssertEqual(ViewWindows.dogBlocksViews(in: stage), applies)
            for dog in stage.graph.ids {
                let trial = room.projected(.dog, to: dog) ?? room
                for behind in stage.graph.ids {
                    XCTAssertEqual(
                        ViewWindows.behindDog(behind, in: trial),
                        applies && stage.graph[behind].front == dog.raw)
                }
            }
            if applies { relevant += 1 }
            if stage.venue == .bus { XCTAssertFalse(tall) }
        }
        XCTAssertGreaterThan(relevant, 0)
    }
}
