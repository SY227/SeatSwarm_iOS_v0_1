import SeatCore
import SeatFlow
import XCTest
@testable import StageIO

final class AdjacencyTests: XCTestCase {
    private func checkSeats(_ graph: SeatGraph) {
        for origin in graph.ids {
            let links = Adjacency.neighbours(of: origin, in: graph)
            let actual = Set(links.map(\.seat))
            let ring = RingProjection(origin: origin, graph: graph)
            XCTAssertEqual(actual.count, links.count)
            XCTAssertEqual(actual, Set(graph.links(origin).map(SeatID.init)))
            XCTAssertEqual(ring.seats, actual)
            XCTAssertEqual(ring.neighbours, links)
            XCTAssertTrue(ring.outer.isEmpty)
            let earshot = Set(graph.audible(origin).map(SeatID.init))
            let quiet = RingProjection(origin: origin, graph: graph, quiet: true)
            XCTAssertEqual(quiet.seats, actual)
            XCTAssertEqual(quiet.outer, earshot.subtracting(actual))
            XCTAssertEqual(Adjacency.earshot(of: origin, in: graph), earshot)
            XCTAssertFalse(earshot.contains(origin))
        }
    }

    func testINV146CampaignRingMatchesEverySeat() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        var totals = [NeighbourKind: Int]()
        for stage in stages {
            let graph = stage.graph
            checkSeats(graph)
            for seat in graph.ids {
                for edge in Adjacency.neighbours(of: seat, in: graph) {
                    totals[edge.kind, default: 0] += 1
                    let from = graph[seat]
                    let to = graph[edge.seat]
                    switch edge.kind {
                    case .bench:
                        XCTAssertNotEqual(from.across, edge.seat.raw)
                        XCTAssertTrue(from.row == to.row || stage.venue == .ferry)
                    case .facing:
                        XCTAssertEqual(from.across, edge.seat.raw)
                        XCTAssertEqual(to.across, seat.raw)
                    case .rowAhead:
                        XCTAssertEqual(stage.venue, .wedding)
                        XCTAssertEqual(from.column, to.column)
                        XCTAssertGreaterThan(from.row, to.row)
                    case .rowBehind:
                        XCTAssertEqual(stage.venue, .wedding)
                        XCTAssertEqual(from.column, to.column)
                        XCTAssertLessThan(from.row, to.row)
                    }
                }
            }
        }
        // Across pairs take precedence when a link has both geometric descriptions.
        XCTAssertEqual(totals, [.bench: 618, .facing: 158, .rowAhead: 32, .rowBehind: 32])
        let count = stages.reduce(0) { $0 + $1.graph.count }
        let pairs = totals.values.reduce(0, +) / 2
        print("INV-146 checked \(stages.count) campaign rooms, \(count) seats and \(pairs) distinct pairs")
        print("INV-146 309 bench, 79 facing, 32 row pairs. Facing takes priority at shared tables.")
    }

    func testINV146DailyRingCoversEverySupportedDate() throws {
        let daily = try DailySeat()
        let cards = DailyDeal.cards
        XCTAssertFalse(cards.isEmpty)
        var verified = [Venue: SeatGraph]()
        // Date changes requests, passengers and scenery. The venue alone selects
        // the graph. Exercise each real deck entry before checking every date.
        for index in cards.indices {
            let stage = try daily.generate(date: index).stage
            XCTAssertEqual(stage.venue, cards[index].venue)
            if let seen = verified[stage.venue] {
                XCTAssertEqual(stage.graph, seen)
            } else {
                checkSeats(stage.graph)
                verified[stage.venue] = stage.graph
            }
        }
        XCTAssertEqual(Set(verified.keys), Set(Venue.allCases))
        var year = [Venue: Int]()
        for date in 0...1_000_000 {
            let venue = try daily.venue(date: date)
            guard venue == cards[date % cards.count].venue, verified[venue] != nil else {
                return XCTFail("Missing geometry for date \(date)")
            }
            if date < 365 { year[venue, default: 0] += 1 }
        }
        XCTAssertEqual(year, [.ferry: 121, .cafe: 77, .concert: 60, .bus: 46, .theater: 45, .wedding: 16])
        XCTAssertThrowsError(try daily.venue(date: -1))
        XCTAssertThrowsError(try daily.venue(date: 1_000_001))
        let last = try daily.generate(date: 1_000_000).stage
        XCTAssertEqual(last.graph, verified[last.venue])
        print("INV-146 checked \(cards.count) cards, \(verified.count) geometries and 1000001 date mappings")
    }
}
