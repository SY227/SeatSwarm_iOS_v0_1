import StageIO
import XCTest
@testable import SeatCore

final class GraphTests: XCTestCase {
    func testGraphTopology() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.map(\.id), Array(1...StageFixtures.expectedCount))
        for stage in stages {
            let graph = stage.graph
            let label = "Stage \(stage.id)"
            XCTAssertTrue((1...16).contains(graph.count), label)
            XCTAssertEqual(graph.ids.map(\.raw), Array(graph.seats.indices), label)
            XCTAssertEqual(stage.initial.count, graph.count, label)
            XCTAssertLessThanOrEqual(stage.cast.count, 15, label)
            XCTAssertEqual(stage.cast.count, Set(stage.cast).count, label)
            XCTAssertEqual(Set(stage.initial.compactMap { $0 }), Set(stage.cast), label)
            XCTAssertEqual(stage.initial.compactMap { $0 }.count, stage.cast.count, label)
            var positions = Set<[Int]>()
            var coordinates = Set<[Int]>()
            for id in graph.ids {
                let seat = graph[id]
                XCTAssertTrue(positions.insert([seat.row, seat.column]).inserted, label)
                XCTAssertTrue(coordinates.insert([seat.x, seat.y]).inserted, label)
                XCTAssertGreaterThanOrEqual(seat.group, 0, label)
                XCTAssertEqual(
                    seat.tags.contains("window"), [.left, .right, .both].contains(seat.side), label)
                let audible = Set(
                    Reference.contacts(graph, id).flatMap { offset in
                        [offset] + Reference.contacts(graph, SeatID(offset))
                    }
                ).subtracting([id.raw])
                XCTAssertEqual(Set(graph.audible(id)), audible, label)
                XCTAssertEqual(Set(seat.neighbors).count, seat.neighbors.count, label)
                let contacts = Reference.contacts(graph, id)
                XCTAssertEqual(Set(graph.links(id)), Set(contacts), label)
                XCTAssertFalse(contacts.contains(id.raw), label)
                for adjacent in seat.neighbors {
                    let peer = SeatID(adjacent)
                    guard graph.contains(peer) else { return XCTFail("Unknown neighbor in " + label) }
                    XCTAssertTrue(graph[peer].neighbors.contains(id.raw), label)
                    XCTAssertEqual(graph[peer].group, seat.group, label)
                }
                if let opposite = seat.across {
                    guard graph.contains(SeatID(opposite)) else {
                        return XCTFail("Unknown opposite in " + label)
                    }
                    XCTAssertEqual(graph[SeatID(opposite)].across, id.raw, label)
                }
                var traced = Set([id.raw])
                var front = seat.front
                while let next = front {
                    guard graph.contains(SeatID(next)), traced.insert(next).inserted else {
                        return XCTFail("Broken sightline in " + label)
                    }
                    front = graph[SeatID(next)].front
                }
            }
            let start = State(stage: stage)
            for index in stage.reserved {
                XCTAssertTrue(graph.contains(SeatID(index)), label)
                XCTAssertTrue(start.seating.locked(SeatID(index)), label)
                XCTAssertNil(start.seating.occupant(SeatID(index)), label)
            }
            for rider in stage.cast where start.rules(rider).contains(where: { $0.preference == .window }) {
                XCTAssertTrue(
                    graph.ids.contains { id in
                        !start.seating.locked(id) && graph[id].side != .none
                    }, "No available window for \(rider) in " + label)
            }
        }
    }
}
