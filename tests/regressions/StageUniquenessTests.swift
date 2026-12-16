import Foundation
import StageIO
import XCTest
@testable import SeatCore

final class StageUniquenessTests: XCTestCase {
    /// Ignore venue, title, decorative tags, rider names and seat indices.
    /// Color the graph with each occupant's rule multiset, then refine using
    /// typed edges. Identical layouts cannot diverge through relabeling.
    private func signature(_ stage: StageDefinition) -> [String] {
        let graph = stage.graph
        var labels = graph.seats.indices.map { i -> String in
            let seat = graph.seats[i]
            let occupant = stage.initial[i].map { rider in
                stage.profiles[rider.rawValue].map { rule in
                    String(describing: rule.preference) + (rule.need ? "!" : "")
                }.sorted().joined(separator: ",")
            }
            let empty = stage.reserved.contains(i) ? "reserved" : "empty"
            return seat.side.rawValue + "|" + (occupant ?? empty)
        }
        var signature = labels.sorted()
        for _ in graph.seats.indices {
            let palette = Set(labels).sorted()
            let ids = labels.map { String(palette.firstIndex(of: $0)!) }
            labels = graph.seats.indices.map { i in
                let seat = graph.seats[i]
                let peers = seat.neighbors.map { ids[$0] }.sorted().joined(separator: ",")
                let front = seat.front.map { ids[$0] } ?? "-"
                let across = seat.across.map { ids[$0] } ?? "-"
                return [ids[i], peers, front, across].joined(separator: "|")
            }
            signature += labels.sorted()
            if Set(labels).count == palette.count { break }
        }
        return signature
    }

    func testINV33DuplicateStageRegression() throws {
        let stages = try StageCatalog.load()
        var seen = [[String]: Int]()
        for stage in stages {
            let old = seen.updateValue(stage.id, forKey: signature(stage))
            XCTAssertNil(old, "Stage \(stage.id) duplicates \(old ?? -1)")
        }
        let files = try StageFixtures.files
        let theater = try XCTUnwrap(files.first { $0.lastPathComponent == "17.json" })
        let concert = try XCTUnwrap(files.first { $0.lastPathComponent == "41.json" })
        let source = try StageFixtures.object(Data(contentsOf: theater))
        var copy = try StageFixtures.object(Data(contentsOf: concert))
        for field in ["graph", "initial", "rules", "today", "cast", "reserved", "events"] {
            copy[field] = source[field]
        }
        copy["timeline"] = source["timeline"]
        copy["duration"] = source["duration"]
        let original = try StageCatalog.decode(Data(contentsOf: theater))
        let duplicate = try StageCatalog.decode(StageFixtures.bytes(copy))
        XCTAssertEqual(signature(original), signature(duplicate))
    }
}
