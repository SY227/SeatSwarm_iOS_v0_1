import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class RampTests: XCTestCase {
    func testINV60CurveLawAndOpening() throws {
        let rooms = try StageCatalog.load()
        guard rooms.count == 48 else { return XCTFail("Expected all 48 rooms") }
        XCTAssertNil(Par(0))
        XCTAssertNil(Par(Int.max))
        let one = try XCTUnwrap(Par(1))
        let eight = try XCTUnwrap(Par(8))
        XCTAssertTrue(try one.permits(XCTUnwrap(Par(3))))
        XCTAssertFalse(try one.permits(XCTUnwrap(Par(4))))
        XCTAssertTrue(try eight.permits(XCTUnwrap(Par(12))))
        XCTAssertFalse(try eight.permits(XCTUnwrap(Par(13))))
        let pars = rooms.prefix(8).map { $0.lanterns.moves }
        XCTAssertEqual(pars, [1, 2, 3, 5, 6, 7, 8, 10])
        let next = RuleReadout(State(stage: rooms[1]))
        XCTAssertLessThanOrEqual(next.pips.filter { !$0 }.count, 2)
        XCTAssertEqual(rooms[2].timeline.count, 2)
        XCTAssertEqual(rooms[4].lesson, .combine)
        for (before, after) in zip(rooms, rooms.dropFirst()) {
            let prior = before.lanterns.moves
            XCTAssertLessThanOrEqual(after.lanterns.moves, max(prior * 3 / 2, prior + 2))
        }
    }

    func testRejectOldCliffAtLoadAndKeepOtherStops() throws {
        let fs = FileManager.default
        let root = fs.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fs.copyItem(at: StageFixtures.root.appendingPathComponent("content/stages"), to: root)
        defer { try? fs.removeItem(at: root) }
        let file = root.appendingPathComponent("bus/02.json")
        var raw = try StageFixtures.object(Data(contentsOf: file))
        // Restore a normal-length, structurally valid ride to isolate
        // adjacency validation from the shortened two-move exception.
        var phases = try XCTUnwrap(raw["timeline"] as? [[String: Any]])
        var next = try XCTUnwrap(phases.first)
        next["at"] = 45 * Ride.hz
        phases.append(next)
        raw["timeline"] = phases
        raw["duration"] = 120 * Ride.hz
        var targets = try XCTUnwrap(raw["lanterns"] as? [String: Int])
        targets["moves"] = 8
        raw["lanterns"] = targets
        let bytes = try StageFixtures.bytes(raw)
        XCTAssertNoThrow(try StageCatalog.decode(bytes))
        try bytes.write(to: file)
        let stages = try StageCatalog.load(at: root) { _, _ in }
        XCTAssertEqual(stages.map(\.id), (1...48).filter { $0 != 2 })
    }

    func testRejectCrowdedTutorialExit() throws {
        let file = StageFixtures.root.appendingPathComponent("content/stages/bus/02.json")
        var raw = try StageFixtures.object(Data(contentsOf: file))
        var layout = try XCTUnwrap(raw["initial"] as? [Any])
        layout.swapAt(7, 8)
        raw["initial"] = layout
        let next = try StageCatalog.decode(StageFixtures.bytes(raw))
        let intro = try XCTUnwrap(StageCatalog.load().first)
        XCTAssertGreaterThan(RuleReadout(State(stage: next)).pips.filter { !$0 }.count, 2)
        XCTAssertThrowsError(try StageCurve.validate(next, after: intro))
    }

    func testINV62OneNewWishAtATime() throws {
        // The tutorial opens on a full bench. Check the background
        // neighbour sign is already green before teaching a named pair.
        let stage = try XCTUnwrap(StageCatalog.load().first)
        let welcome = RuleReadout(State(stage: stage))
        XCTAssertTrue(welcome.lines.contains { $0.glyph == .company && $0.status == .satisfied })
        var seen: Set<String> = ["company"]
        for stage in try StageCatalog.load() {
            let room = State(stage: stage)
            var kinds = Set<String>()
            for rider in stage.cast {
                let read = RuleReadout(room, selected: rider)
                for rule in room.rules(rider) {
                    let glyph = RuleGlyph(rule.preference)
                    XCTAssertTrue(read.lines.contains { $0.glyph == glyph && !$0.text.isEmpty })
                    let kind = String(describing: rule.preference).prefix { $0 != "(" }
                    kinds.insert(String(kind))
                }
            }
            let added = kinds.subtracting(seen)
            XCTAssertLessThanOrEqual(added.count, 1, "Stop \(stage.id) teaches \(added.sorted())")
            if stage.id == 2 { XCTAssertEqual(added, ["avoid"]) }
            seen.formUnion(kinds)
        }
    }
}
