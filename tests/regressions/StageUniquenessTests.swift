import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class StageUniquenessTests: XCTestCase {
    /// Ignore venue, title, decorative tags, rider names and seat indices.
    /// Color the graph with each occupant's rule multiset, then refine using
    /// typed edges. Identical layouts cannot diverge through relabeling.
    fileprivate static func signature(_ stage: StageDefinition) -> [String] {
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
            let old = seen.updateValue(stage.id, forKey: Self.signature(stage))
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
        XCTAssertEqual(Self.signature(original), Self.signature(duplicate))
    }
}

final class DailySeatTests: XCTestCase {
    func testArchiveNeverExpires() throws {
        let policy = EngagementPolicy(dailySeat: true)
        XCTAssertTrue(policy.offers(day: 0, today: 5000))
        XCTAssertTrue(policy.offers(day: 5000, today: 5000))
        XCTAssertFalse(policy.offers(day: -1, today: 5000))
        XCTAssertFalse(policy.offers(day: 5001, today: 5000))
        XCTAssertFalse(EngagementPolicy().offers(day: 0, today: 0))
        let encoded = try JSONEncoder().encode(policy)
        let keys = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Bool])
        XCTAssertEqual(keys, ["dailySeat": true])
        for key in ["energy", "streak", "notifications", "timedReward", "price"] {
            let bytes = try JSONSerialization.data(withJSONObject: ["dailySeat": true, key: true])
            XCTAssertThrowsError(try JSONDecoder().decode(EngagementPolicy.self, from: bytes))
        }
    }

    func testNoPurchaseDuringPlay() throws {
        let stages = try StageCatalog.load()
        var route = Journey(validatedStages: stages)
        var random = RNG(seed: 7405)
        let archive = EngagementPolicy(dailySeat: true)
        var observedGate = false
        var reachedMenu = false
        for _ in 0..<10_000 {
            let today = random.next(3650)
            let missed = random.next(today + 1)
            XCTAssertTrue(archive.offers(day: missed, today: today))
            let choice = random.next(6)
            switch route.screen {
            case .opening, .transition, .ending:
                route.send(.skip)
            case .settings:
                route.send(.back)
            case .menu:
                reachedMenu = true
                route.send(choice == 0 ? .settings : choice == 1 ? .journey : .resume)
            case .map:
                route.send(choice < 2 ? .back : .play(route.current))
            case .stage(let id):
                let paid = choice == 0
                let gate = EngagementPolicy.requiresPass(
                    for: id, daily: false, tour: false, storyFlow: true, unlocked: paid, inRoom: false)
                XCTAssertEqual(gate, id >= 9 && !paid)
                observedGate = observedGate || gate
                XCTAssertFalse(
                    EngagementPolicy.requiresPass(
                        for: id, daily: false, tour: false, storyFlow: true, unlocked: paid, inRoom: true))
                XCTAssertFalse(
                    EngagementPolicy.requiresPass(
                        for: id, daily: true, tour: false, storyFlow: true, unlocked: paid, inRoom: false))
                if gate || choice == 1 {
                    route.send(.back)
                } else {
                    route.send(.finish(happyTicks: 50, elapsed: 80, swaps: 2))
                }
            }
        }
        XCTAssertTrue(reachedMenu && observedGate)
    }

    func testDailyValidity() throws {
        let environment = ProcessInfo.processInfo.environment
        let requested = Int(environment["DAILY_DAYS"] ?? "") ?? 0
        let days = max(environment["DEEP"] == "1" ? 3650 : 100, requested)
        let generator = try DailySeat()
        var seen = Set<[String]>()
        var visited = Set<Venue>()
        for source in try StageCatalog.load() {
            seen.insert(StageUniquenessTests.signature(source))
        }
        for date in 0..<days {
            let daily = try generator.generate(date: date)
            let stage = daily.stage
            XCTAssertEqual(stage.fingerprint, try generator.generate(date: date).stage.fingerprint)
            XCTAssertTrue(seen.insert(StageUniquenessTests.signature(stage)).inserted, "date \(date)")
            XCTAssertTrue((6...12).contains(stage.lanterns.moves))
            XCTAssertEqual(daily.solution.count, stage.lanterns.moves)
            visited.insert(stage.venue)
            var room = State(stage: stage)
            for command in daily.solution {
                while room.tick + 1 < command.tick { room.advance() }
                room.advance([command.event])
                for _ in 0..<room.tuning.animTicks { room.advance() }
                XCTAssertTrue(room.violations().isEmpty)
                if room.metrics.committed.isMultiple(of: 2) { XCTAssertTrue(room.happy, "date \(date)") }
            }
            XCTAssertEqual(room.metrics.committed, daily.solution.count)
            XCTAssertTrue(room.happy)
            XCTAssertGreaterThanOrEqual(room.tick, stage.lastWaveTick)
        }
        XCTAssertEqual(visited, Set(Venue.allCases))
        print("INV-73 checked \(days) UTC dates twice. Unique INV-33 signatures and guarded solutions.")
    }
}
