import Foundation
import StageIO
import XCTest
@testable import SeatCore

final class StageValidationTests: XCTestCase {
    private func reject(_ bytes: Data, _ trial: String) {
        XCTAssertThrowsError(try StageCatalog.decode(bytes), trial) { error in
            XCTAssertTrue(error is StageError, "\(trial) leaked \(error) instead of StageError")
        }
    }

    func testMalformedStageValidation() throws {
        let files = try StageFixtures.files
        XCTAssertEqual(files.count, StageFixtures.expectedCount)
        // Check reciprocal links even in the legacy topology-only decoder,
        // where an independent floor-plan check cannot mask a broken edge.
        let asymmetric = [
            Cushion(
                x: 300, y: 260, row: 0, column: 0, group: 0, side: .left, neighbors: [1],
                front: nil, across: nil, tags: ["window"]),
            Cushion(
                x: 550, y: 260, row: 0, column: 1, group: 0, side: .none, neighbors: [],
                front: nil, across: nil, tags: []),
        ]
        XCTAssertThrowsError(try SeatGraph(seats: asymmetric))
        var noWindowCheck = false
        for file in files {
            let bytes = try Data(contentsOf: file)
            let stage = try StageCatalog.decode(bytes)
            let raw = try StageFixtures.object(bytes)
            let name = file.lastPathComponent

            func replacing(_ key: String, _ value: Any, _ why: String) throws {
                var altered = raw
                altered[key] = value
                reject(try StageFixtures.bytes(altered), name + " " + why)
            }

            try replacing("id", 0, "legacy id cannot shadow a shipped stage")
            try replacing("venue", "unknown", "unknown venue")
            try replacing("duration", -1, "negative duration")
            try replacing("target", 101, "impossible target")
            try replacing("reserved", [stage.graph.count], "unknown reserved seat")
            try replacing("initial", [], "wrong initial length")
            try replacing("timeline", [], "no initial scenery")
            var profiles = try XCTUnwrap(raw["rules"] as? [[String]])
            profiles[0] = ["invalid!"]
            try replacing("rules", profiles, "unrecognized rule")
            profiles[0] = ["window", "company", "sightline", "likesNoise"]
            try replacing("rules", profiles, "too many active preferences")
            try replacing(
                "events", [["at": Ride.perCharTicks, "change": Change.dogOn.rawValue]],
                "boarding before departure")
            var initial = try XCTUnwrap(raw["initial"] as? [Any])
            let riders = initial.indices.filter { !(initial[$0] is NSNull) }
            guard riders.count >= 2 else { return XCTFail("Need at least two riders") }
            initial[try XCTUnwrap(initial.firstIndex { $0 is NSNull })] = initial[riders[0]]
            try replacing("initial", initial, "duplicate rider")
            try replacing("reserved", [riders[0]], "occupied reservation")

            let events: [[String: Any]] = [["at": stage.duration + 1, "change": Change.frontNoise.rawValue]]
            try replacing("events", events, "event after the end")
            try replacing("events", [["at": 1, "change": Change.sunLeft.rawValue]], "unannounced event")
            var phases = try XCTUnwrap(raw["timeline"] as? [[String: Any]])
            var second = phases[0]
            second["at"] = Ride.telegraphTicks - 1
            second["scenery"] = "nature"
            second["side"] = "both"
            try replacing("timeline", [phases[0], second], "insufficient advance warning")
            phases[0]["light"] = 101
            try replacing("timeline", phases, "invalid brightness")

            let graph = try XCTUnwrap(raw["graph"] as? [String: Any])
            let places = try XCTUnwrap(graph["seats"] as? [[String: Any]])
            func brokenGraph(_ why: String, _ change: (inout [[String: Any]]) -> Void) throws {
                var updated = graph
                var copy = places
                change(&copy)
                updated["seats"] = copy
                try replacing("graph", updated, why)
            }
            try brokenGraph("unknown seat") { $0[0]["neighbors"] = [stage.graph.count] }
            try brokenGraph("self-neighbor") { $0[0]["neighbors"] = [0] }
            try brokenGraph("neighbor overflow") { $0[0]["neighbors"] = [Int.max] }
            try brokenGraph("self sightline") { $0[0]["front"] = 0 }
            try brokenGraph("bad opposite") { $0[0]["across"] = stage.graph.count }
            try brokenGraph("duplicate location") { $0[1] = $0[0] }
            try brokenGraph("invalid row") { $0[0]["row"] = Int.max }
            try brokenGraph("invalid sightline") { $0[0]["front"] = -1 }
            try brokenGraph("too many seats for key") { $0 = Array(repeating: places[0], count: 17) }
            if let contact = stage.graph.ids.first(where: { !stage.graph[$0].neighbors.isEmpty }) {
                try brokenGraph("asymmetric neighbors") { $0[contact.raw]["neighbors"] = [Int]() }
            }
            let start = State(stage: stage)
            if stage.cast.contains(where: { rider in
                start.rules(rider).contains { $0.preference == .window }
            }) {
                noWindowCheck = true
                try brokenGraph("no reachable window") { seats in
                    for index in seats.indices { seats[index]["side"] = "none" }
                }
            }
        }
        XCTAssertTrue(noWindowCheck)
    }

    func testFuzzStageBytes() throws {
        var random = RNG(seed: 0x21_C0FFEE)
        let docs = try StageFixtures.files.map { try Data(contentsOf: $0) }
        for bytes in docs {
            for _ in 0..<(deep ? 128 : 8) {
                let end = random.next(bytes.count)
                let short = bytes.prefix(end)
                if short.last != UInt8(ascii: "}") { reject(short, "truncated JSON") }
                var altered = bytes
                altered[end] ^= UInt8(1 + random.next(255))
                do {
                    let stage = try StageCatalog.decode(altered)
                    let world = State(stage: stage)
                    XCTAssertTrue(world.violations().isEmpty)
                    XCTAssertTrue(Audit.matchesReference(world))
                } catch {
                    XCTAssertTrue(error is StageError, "Untyped stage error \(error)")
                }
            }
        }
        for payload: [UInt8] in [[0], [123, 34, 255, 34, 58, 49, 125], [123, 34, 9, 34, 58, 49, 125]] {
            reject(Data(payload), "damaged JSON object key")
        }
    }
}
