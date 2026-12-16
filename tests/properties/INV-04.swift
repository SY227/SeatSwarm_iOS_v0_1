@testable import SeatCore

extension Audit {
    static func noLockedOccupancy(_ state: State) -> Bool {
        for seat in state.graph.ids where state.seating.locked(seat) {
            if state.seating.occupant(seat) != nil { return false }
            if state.swaps.contains(where: { $0.move.to == seat }) { return false }
        }
        return true
    }
}
