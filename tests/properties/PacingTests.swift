import SeatCore
import SeatPersonas
import StageIO
import XCTest

final class PacingTests: XCTestCase {
    private struct Row {
        var budget = 0
        var survivors = [0, 0, 0]
        var choicesA = 0
        var choicesC = 0
        var rescues = 0
        var forks = 0
        var chains = 0
        var replays = 0
        var digest: UInt64 = 14695981039346656037
    }

    func testMatchedRushSurvivalAndDecisions() throws {
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        let generator = RushGenerator(stages: stages)
        let seeds: [UInt64] = [227, 228, 229, 230]
        let speeds = Array(stride(from: 90, through: 300, by: 30))
        var rows = Array(repeating: Row(), count: 16)
        let cohort = seeds.count * speeds.count * Venue.allCases.count
        for venue in Venue.allCases {
            for raw in seeds {
                var live = Array(repeating: [true, true, true], count: speeds.count)
                var fixed = 0
                for index in rows.indices {
                    let wave = try XCTUnwrap(
                        generator.verifiedWave(seed: RushSeed(raw), venue: venue, index: index + 1),
                        "\(venue) seed \(raw) wave \(index + 1)")
                    if index == 0 { fixed = wave.budgetTicks }
                    let routes = try CommuterPacing(wave).routes
                    var row = rows[index]
                    if row.budget != 0 { XCTAssertEqual(row.budget, wave.budgetTicks) }
                    row.budget = wave.budgetTicks
                    // Collapse equal net costs at one shared decision speed.
                    // A forced solution with no distinct alternative scores zero.
                    let costs = routes.map { $0.cost(think: 3 * Ride.hz) }
                    let adjusted = routes.map { $0.cost(think: 3 * Ride.hz) - $0.grace }
                    row.choicesA += Set(adjusted).count - 1
                    row.choicesC += Set(costs).count - 1
                    for route in routes {
                        row.digest = (row.digest ^ route.hash) &* 1099511628211
                        row.chains += route.chains
                        row.replays += 1
                    }
                    for (bot, think) in speeds.enumerated() {
                        let wins = routes.filter { $0.clears(wave, think: think) }
                        let cost = try XCTUnwrap(routes.map { $0.cost(think: think) }.min())
                        let clears = [!wins.isEmpty, cost <= wave.budgetTicks, cost <= fixed]
                        if let winner = wins.first, !clears[1] {
                            let hash = try winner.replay(wave, think: think)
                            row.digest = (row.digest ^ hash) &* 1099511628211
                            row.replays += 1
                            row.rescues += 1
                            if routes.contains(where: { $0.moves == 2 && $0.grace == 0 }) {
                                row.forks += 1
                            }
                        }
                        for variant in clears.indices {
                            live[bot][variant] = live[bot][variant] && clears[variant]
                            if live[bot][variant] { row.survivors[variant] += 1 }
                        }
                    }
                    XCTAssertTrue(live[0][0], "\(venue) seed \(raw) wave \(index + 1)")
                    rows[index] = row
                }
            }
        }
        print("PACING cohort \(cohort) venues \(Venue.allCases.count) seeds \(seeds) think \(speeds)")
        print("PACING wave ticks aliveA aliveB aliveC choicesA choicesC saves forks chains replays digest")
        for (index, row) in rows.enumerated() {
            var counts = [index + 1, row.budget] + row.survivors
            counts += [row.choicesA, row.choicesC, row.rescues, row.forks, row.chains, row.replays]
            print("PACING " + counts.map(String.init).joined(separator: " ") + " \(row.digest)")
        }
        for index in 1..<12 {
            XCTAssertLessThan(rows[index].budget, rows[index - 1].budget)
        }
        XCTAssertEqual(rows[6].survivors[0], cohort)
        XCTAssertLessThan(rows[11].survivors[0], rows[6].survivors[0])
        XCTAssertGreaterThan(rows[15].survivors[0], 0)
        XCTAssertGreaterThan(rows.reduce(0) { $0 + $1.chains }, 0)
        XCTAssertGreaterThan(rows.reduce(0) { $0 + $1.forks }, 0)
        XCTAssertGreaterThan(rows.reduce(0) { $0 + $1.choicesA - $1.choicesC }, 0)
    }
}
