import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class PeekTests: XCTestCase {
    func testINV151SettledOrderAndHeldFinger() throws {
        var rng = RNG(seed: 151)
        var sessions = 0
        for route in try StageCatalog.load() {
            var room = State(stage: route, commitGuard: false)
            var list = PeekList()
            XCTAssertTrue(list.refresh(room, reading: RuleReadout(room), dragging: false))
            for _ in 0..<24 {
                let frozen = list.rows
                let actor = route.cast[rng.next(route.cast.count)]
                let seat = room.graph.ids[rng.next(room.graph.count)]
                room.advance([.drop(actor, seat)])
                if !room.swaps.isEmpty || !room.buffered.isEmpty {
                    XCTAssertFalse(list.refresh(room, reading: RuleReadout(room), dragging: false))
                }
                for _ in 0..<(room.tuning.animTicks + room.tuning.confirmTicks + 2) { room.advance() }
                XCTAssertFalse(list.refresh(room, reading: RuleReadout(room), dragging: true))
                XCTAssertEqual(list.rows, frozen)
                if !room.swaps.isEmpty || !room.buffered.isEmpty { continue }
                list.refresh(room, reading: RuleReadout(room), dragging: false)
                XCTAssertEqual(Set(list.rows.map(\.rider)), Set(route.cast))
                XCTAssertEqual(list.rows.count, route.cast.count)
                var unhappy = [Species]()
                var waiting = [Species]()
                var happy = [Species]()
                for who in route.cast {
                    let row = try XCTUnwrap(list.rows.first { $0.rider == who })
                    let wish = room.rules(who).first { $0.need && !room.satisfied($0.preference, for: who) }
                    XCTAssertEqual(row.glyph, wish.map { RuleGlyph($0.preference) })
                    if room.seating.seat(of: who) == nil {
                        waiting.append(who)
                        XCTAssertEqual(row.status, .unseated)
                    } else if wish == nil {
                        happy.append(who)
                        XCTAssertEqual(row.status, .happy)
                    } else {
                        unhappy.append(who)
                        XCTAssertEqual(row.status, .unhappy)
                    }
                    XCTAssertTrue(row.spoken.contains(who.riderName))
                    XCTAssertTrue(row.spoken.contains(row.status.rawValue))
                }
                XCTAssertEqual(list.rows.map(\.rider), unhappy + waiting + happy)
                sessions += 1
            }
        }
        XCTAssertGreaterThanOrEqual(sessions, 48)
        print("INV-151 checked \(sessions) settled casts and held-finger snapshots.")
    }

    func testINV151DepartingRidersRemainInTheList() throws {
        var samples = 0
        for route in try StageCatalog.load() {
            for stop in route.events where stop.change == .dogOff || stop.change == .skunkOff {
                let rider = try XCTUnwrap(stop.change.rider)
                var room = State(stage: route)
                var list = PeekList()
                list.refresh(room, reading: RuleReadout(room), dragging: false)
                room.waitTicks(stop.at)
                list.refresh(room, reading: RuleReadout(room), dragging: false)
                XCTAssertEqual(list.rows.count, route.cast.count)
                let row = try XCTUnwrap(list.rows.first { $0.rider == rider })
                XCTAssertEqual(row.status, .unseated)
                let ranks = list.rows.map { PeekStatus.allCases.firstIndex(of: $0.status) ?? -1 }
                XCTAssertEqual(ranks, ranks.sorted())
                samples += 1
            }
        }
        XCTAssertGreaterThan(samples, 0)
    }

    func testINV152RowCopyAndNoLiveNumbers() throws {
        for route in try StageCatalog.load() {
            let room = State(stage: route)
            var list = PeekList()
            list.refresh(room, reading: RuleReadout(room), dragging: false)
            for row in list.rows {
                XCTAssertFalse(row.text.isEmpty)
                let direction = Adjacency.directions(in: route.graph)
                switch row.glyph {
                case .company, .alone, .near, .avoid, .nearGroup, .freshAir, .quiet:
                    XCTAssertTrue(row.spoken.contains(direction))
                case .bakery, .window, .sightline, .openView, .scenery, .likesNoise, .sheltered,
                    .faceTravel, nil:
                    XCTAssertFalse(row.spoken.contains(direction))
                }
                XCTAssertLessThanOrEqual(row.text.split(separator: " ").count + 1, 8)
                XCTAssertFalse(row.text.contains(where: { $0.isNumber }))
            }
        }
    }
}
