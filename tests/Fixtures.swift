import Foundation
import XCTest

@testable import SeatCore

let seats = (0..<10).map(SeatID.init)
let animals = Species.allCases
let deep = ProcessInfo.processInfo.environment["DEEP"] == "1"
let flags = [true, false]
let maxLatency = 36

/// Representative, non-mutating choices in seat order. Projection itself is
/// tested independently against unguarded swaps and a reference evaluator.
func candidates(_ state: State, moving who: Species) -> [SeatID] {
    seats.filter { state.canMove(who, to: $0) }
}

func firstPair(_ state: State) throws -> (Species, SeatID, SeatID) {
    for who in animals {
        let choices = candidates(state, moving: who)
        if choices.count >= 2 { return (who, choices[0], choices[1]) }
    }
    throw FixtureError.noPair
}

extension State {
    mutating func waitTicks(_ count: Int) {
        precondition(count >= 0)
        for _ in 0..<count { advance() }
    }

    var moods: [UInt16] { animals.map { satisfaction($0) } }
    var occupants: [Species?] { seats.map { seating.occupant($0) } }
    var idle: Bool { swaps.isEmpty && buffered.isEmpty }
}

enum Audit {
    /// A fresh error terminates a stream at its first counterexample.
    static func check(_ before: State, _ after: State) -> String? {
        if after.tick != before.tick + 1 { return "tick advance" }
        if let issue = after.violations().first { return issue }
        if !noDoubleOccupancy(after) { return "INV-01 duplicate animal in seats" }
        if !seatingBijection(after) { return "INV-02 inconsistent maps" }
        if !everyCharacterPlaced(after) { return "INV-03 location mismatch" }
        if !noLockedOccupancy(after) { return "INV-04 locked seat" }
        if !bufferNoConflicts(after) { return "INV-05 overlap" }
        if !commitIsLocal(before, after) { return "INV-06 nonlocal commit" }
        if after.metrics.maxLatency > maxLatency { return "INV-09 late commit" }
        if !matchesReference(after) { return "INV-13 reference disagreement" }
        if !commitGuardMonotone(before, after) { return "INV-18 harmful commit" }
        return nil
    }
}
enum FixtureError: Error { case noPair }
