import Foundation
import StageIO
import XCTest
@testable import SeatCore

/// Reproduce the Build 5 refusals with the same candidate boards and both
/// values of the old log bit. Every trial uses the live queue and animation.
final class EverySeatTests: XCTestCase {
    func testSW1EverySeat() throws {
        let full = deep || ProcessInfo.processInfo.environment["SW1_ALL"] == "1"
        let stops = try StageCatalog.load().filter { full || [1, 2, 7, 8, 15, 23, 24, 48].contains($0.id) }
        XCTAssertEqual(stops.count, full ? 48 : 8)
        var count = 0, oldRefusals = 0
        for stop in stops {
            var checks = 0
            for flag in flags {
                var room = State(stage: stop, seed: 227, commitGuard: flag)
                var rng = RNG(seed: 227)
                while !room.ended {
                    let cast = stop.cast.filter { room.seating.seat(of: $0) != nil }
                    for rider in cast {
                        let start = try XCTUnwrap(room.seating.seat(of: rider))
                        for target in room.graph.ids where target != start {
                            let forecast = room.drop(rider, on: target)
                            var trial = room
                            trial.advance([.drop(rider, target)])
                            for _ in 0..<trial.tuning.animTicks
                            where trial.metrics.committed == room.metrics.committed {
                                trial.advance()
                            }
                            guard trial.metrics.committed == room.metrics.committed + 1,
                                trial.lastCommits.first?.to == target,
                                trial.lastCommits.first?.mover == rider,
                                trial.lastMoods.count == 1, trial.metrics.guardRejected == 0
                            else {
                                return XCTFail(
                                    "Stop \(stop.id), tick \(room.tick), rider \(rider), slot \(target.raw), replay bit \(flag)"
                                )
                            }
                            if case .lands(_, .worse) = forecast { oldRefusals += 1 }
                            checks += 1
                        }
                    }
                    let rider = cast[rng.next(cast.count)]
                    let choices = room.graph.ids.filter { $0 != room.seating.seat(of: rider) }
                    room.advance([.drop(rider, choices[rng.next(choices.count)])])
                    room.waitTicks(Ride.hz - 1)
                }
            }
            count += checks
            print("SW-1 stop \(stop.id) slots \(stop.graph.count) trials \(checks) refusals 0 silent 0")
        }
        XCTAssertGreaterThan(oldRefusals, 0)
        print(
            "SW-1 \(stops.count) stops, \(count) rider-slot checks, \(oldRefusals) adverse, 0 refusals, 0 locks, 0 silent"
        )
    }

    func testINV81DistinctSeatInventory() throws {
        for stop in try StageCatalog.load() {
            let layout = stop.venueLayout
            XCTAssertEqual(layout.slots.map(\.id), stop.graph.ids)
            let count = [15: 11, 23: 11, 24: 10][stop.id] ?? (stop.venue == .wedding ? 10 : 12)
            XCTAssertEqual(layout.slots.count, count)
            for slot in layout.slots {
                let point = stop.graph[slot.id]
                XCTAssertTrue(slot.frame.contains(x: point.x, y: point.y))
                XCTAssertEqual(slot.tags, Set(point.tags))
            }
        }
    }

    func testINV80ReleaseOnLastFrameBeforeDeparture() throws {
        var checked = 0
        for stage in try StageCatalog.load() {
            for leave in stage.events where leave.change == .dogOff || leave.change == .skunkOff {
                let rider = try XCTUnwrap(leave.change.rider)
                for flag in flags {
                    var room = State(stage: stage, commitGuard: flag)
                    room.waitTicks(leave.at - 1)
                    let origin = try XCTUnwrap(room.seating.seat(of: rider))
                    let destination = try XCTUnwrap(room.seating.seat(of: .bunny))
                    room.advance([.drop(rider, destination)])
                    XCTAssertEqual(room.event, leave.change)
                    XCTAssertEqual(room.metrics.drops, 1)
                    XCTAssertEqual(room.metrics.committed, 1)
                    XCTAssertEqual(room.lastCommits.first?.to, destination)
                    XCTAssertEqual(room.lastMoods.count, 1)
                    XCTAssertEqual(room.seating.seat(of: .bunny), origin)
                    XCTAssertEqual(room.seating.location(rider), .departed)
                    XCTAssertNil(room.seating.occupant(destination))
                    XCTAssertTrue(room.violations().isEmpty)
                    checked += 1
                }
            }
        }
        XCTAssertEqual(checked, 20)
    }

    func testINV83ReturnChoosesClosestEmptySlot() throws {
        var checked = 0
        for stage in try StageCatalog.load() {
            let doors = try XCTUnwrap(stage.layout?.doors)
            for leave in stage.events where leave.change == .dogOff || leave.change == .skunkOff {
                let rider = try XCTUnwrap(leave.change.rider)
                let board = try XCTUnwrap(stage.events.first { $0.at > leave.at && $0.change.rider == rider })
                var state = State(stage: stage)
                let id = try XCTUnwrap(state.seating.seat(of: rider))
                state.waitTicks(leave.at)
                XCTAssertNil(state.seating.occupant(id))
                state.advance([.drop(.bunny, id)])
                state.waitTicks(board.at - state.tick - Ride.telegraphTicks)
                XCTAssertEqual(state.seating.location(rider), .waiting)
                XCTAssertEqual(state.seating.occupant(id), .bunny)
                let free = stage.graph.ids.filter { state.seating.occupant($0) == nil }
                func distance(_ seat: SeatID) -> Int {
                    doors.map { $0.distanceSquared(to: stage.graph[seat]) }.min() ?? Int.max
                }
                let expected = free.min { (distance($0), $0.raw) < (distance($1), $1.raw) }
                state.waitTicks(Ride.telegraphTicks)
                XCTAssertNotNil(expected)
                XCTAssertEqual(state.seating.seat(of: rider), expected)
                XCTAssertEqual(state.seating.occupant(id), .bunny)
                checked += 1
            }
        }
        XCTAssertEqual(checked, 10)
    }
}
