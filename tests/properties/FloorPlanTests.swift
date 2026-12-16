import Foundation
import StageIO
import XCTest
@testable import SeatCore

final class FloorPlanTests: XCTestCase {
    func testINV49GeometryIsAuthoritative() throws {
        var plans = Set<String>()
        for file in try StageFixtures.files {
            let data = try Data(contentsOf: file)
            let stage = try StageCatalog.decode(data)
            let plan = try XCTUnwrap(stage.layout)
            let seats = stage.graph.seats
            XCTAssertEqual(try plan.derive(seats), seats)
            plans.insert(seats.map { "\($0.x),\($0.y)" }.joined(separator: "/"))
            for (i, p) in seats.enumerated() {
                for (j, q) in seats.enumerated() where j != i {
                    let dx = p.x - q.x, dy = p.y - q.y
                    let squared = dx * dx + dy * dy
                    if p.neighbors.contains(j) {
                        XCTAssertLessThanOrEqual(16 * squared, 25 * plan.pitch * plan.pitch)
                    } else {
                        XCTAssertGreaterThanOrEqual(4 * squared, 9 * plan.pitch * plan.pitch)
                    }
                }
                if let ahead = p.front {
                    if plan.travel {
                        XCTAssertGreaterThan(seats[ahead].x, p.x)
                    } else {
                        XCTAssertLessThan(seats[ahead].y, p.y)
                    }
                }
                if let other = p.across {
                    let q = seats[other]
                    XCTAssertTrue(
                        plan.tables.contains {
                            $0.contains(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
                        })
                }
                let touchesGlass = plan.windows.contains {
                    $0.distanceSquared(to: p) * 4 <= plan.pitch * plan.pitch
                }
                XCTAssertEqual(p.tags.contains("window"), touchesGlass)
            }
            var raw = try StageFixtures.object(data)
            var graph = try XCTUnwrap(raw["graph"] as? [String: Any])
            var points = try XCTUnwrap(graph["seats"] as? [[String: Any]])
            points[0]["tags"] = seats[0].tags + ["unearned"]
            graph["seats"] = points
            raw["graph"] = graph
            XCTAssertThrowsError(try StageCatalog.decode(StageFixtures.bytes(raw)))
        }
        XCTAssertEqual(plans.count, Venue.allCases.count + 3)
    }

    func testINV50PathsAndTouchTargets() throws {
        for stage in try StageCatalog.load() {
            let plan = try XCTUnwrap(stage.layout)
            XCTAssertFalse(plan.doors.isEmpty)
            XCTAssertFalse(plan.aisle.isEmpty)
            XCTAssertTrue(plan.aisle.allSatisfy { min($0.width, $0.height) * 5 >= 3 * plan.pitch })
            XCTAssertGreaterThanOrEqual(667 * 66 * plan.pitch, 56 * 100 * plan.width)
            XCTAssertGreaterThanOrEqual((375 - 70) * plan.pitch, 56 * plan.height)
            for p in stage.graph.seats {
                for rect in plan.aisle + plan.doors {
                    XCTAssertFalse(rect.intersects(p, diameter: plan.pitch))
                }
                for q in stage.graph.seats where p != q {
                    let dw = max(0, plan.pitch - abs(p.x - q.x))
                    let dh = max(0, plan.pitch - abs(p.y - q.y))
                    XCTAssertLessThanOrEqual(dw * dh * 20, plan.pitch * plan.pitch)
                }
            }
        }
    }

    func testMalformedDimensionsThrowWithoutBuildingAnInvertedRange() throws {
        let url = try XCTUnwrap(StageFixtures.files.first)
        var file = try StageFixtures.object(Data(contentsOf: url))
        var graph = try XCTUnwrap(file["graph"] as? [String: Any])
        var plan = try XCTUnwrap(graph["layout"] as? [String: Any])
        for height in [-1, 0, 120, Int.max] {
            plan["height"] = height
            graph["layout"] = plan
            file["graph"] = graph
            XCTAssertThrowsError(try StageCatalog.decode(StageFixtures.bytes(file)))
        }
    }

    func testTodaysAvoidanceIsLive() throws {
        let stage = try XCTUnwrap(StageCatalog.load().dropFirst().first)
        let room = State(stage: stage, commitGuard: false)
        var outcomes = Set<Bool>()
        for rider in stage.cast {
            for rule in stage.today[rider.rawValue] {
                guard case .avoid(let other) = rule.preference else { continue }
                XCTAssertTrue(rule.need)
                XCTAssertFalse(room.satisfied(rule.preference, for: rider))
                for target in stage.graph.ids {
                    guard let after = room.projected(rider, to: target) else { continue }
                    let met = after.satisfied(rule.preference, for: rider)
                    let neighbors = Reference.contacts(stage.graph, target)
                    let partner = try XCTUnwrap(after.seating.seat(of: other))
                    XCTAssertEqual(met, !neighbors.contains(partner.raw))
                    outcomes.insert(met)
                }
            }
        }
        XCTAssertEqual(outcomes, [true, false])
        XCTAssertThrowsError(try Rule(token: "avoid(dinosaur)!"))
    }
}
