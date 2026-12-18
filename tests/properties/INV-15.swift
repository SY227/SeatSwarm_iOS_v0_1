import XCTest

@testable import SeatCore

final class TelegraphTests: XCTestCase {
    func testEveryScriptedChangeAnnouncedAndRateLimited() throws {
        for flag in flags {
            XCTAssertTrue(animals.allSatisfy { (1...3).contains($0.rules.count) })
            var state = State(commitGuard: flag)
            var firstSeen: [Change: Int] = [:]
            var lastChange: [Species: Int] = [:]
            var lastVenue = 0
            var observed: [Change] = []
            var activeSun: Int?
            var activeNoise: Int?
            while state.tick < State.duration {
                state.advance()
                if let cue = state.warning, firstSeen[cue] == nil { firstSeen[cue] = state.tick }
                if let change = state.event {
                    let announced = try XCTUnwrap(firstSeen.removeValue(forKey: change))
                    XCTAssertGreaterThanOrEqual(state.tick - announced, 90)
                    XCTAssertGreaterThanOrEqual(state.tick - lastVenue, 900)
                    lastVenue = state.tick
                    var affected: [Species]
                    switch change {
                    case .sunLeft:
                        activeSun = 0
                        affected = [.cat]
                    case .sunRight:
                        activeSun = 4
                        affected = [.cat]
                    case .frontNoise:
                        activeNoise = 0
                        affected = [.owl]
                    case .rearNoise:
                        activeNoise = 1
                        affected = [.owl]
                    case .openSky:
                        activeSun = nil
                        activeNoise = nil
                        affected = [.cat, .owl]
                    case .dogOff, .dogOn: affected = activeSun == nil ? [.dog] : [.dog, .cat]
                    case .skunkOff, .skunkOn: affected = activeSun == nil ? [.skunk] : [.skunk, .cat]
                    case .expressStop, .rushCounter: return XCTFail("Remix event entered classic ride")
                    }
                    for who in affected {
                        if let previous = lastChange[who] {
                            XCTAssertGreaterThanOrEqual(state.tick - previous, 1_200)
                        }
                        lastChange[who] = state.tick
                    }
                    observed.append(change)
                }
                XCTAssertEqual(state.sun, activeSun)
                XCTAssertEqual(state.noisyRow, activeNoise)
            }
            XCTAssertEqual(observed, Ride.events.map(\.change))
            XCTAssertGreaterThanOrEqual(State.duration, 60 * 300)
        }
    }

    func testChangesDoNotLeaveAffectedPassengerInFlight() throws {
        var state = State(commitGuard: false)
        for stop in Ride.events {
            state.waitTicks(stop.at - state.tick - 2)
            let who = stop.change.rider ?? .cat
            if let target = candidates(state, moving: who).first {
                state.advance([.drop(who, target)])
            } else {
                state.advance()
            }
            var sawEvent = false
            for _ in 0...maxLatency {
                state.advance()
                if let event = state.event {
                    XCTAssertEqual(event, stop.change)
                    XCTAssertFalse(state.swaps.contains(where: { $0.move.touches(who) }))
                    sawEvent = true
                    break
                }
            }
            XCTAssertTrue(sawEvent, "Event was lost while \(who) swapped")
        }
    }
}
