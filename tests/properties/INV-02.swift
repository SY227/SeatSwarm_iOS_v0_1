@testable import SeatCore

extension Audit {
    static func seatingBijection(_ state: State) -> Bool {
        let map = state.seating
        for seat in state.graph.ids {
            if let who = map.occupant(seat), map.location(who) != .seated(seat) { return false }
        }
        for who in animals {
            if let seat = map.seat(of: who), !state.graph.ids.contains(seat) || map.occupant(seat) != who {
                return false
            }
        }
        return true
    }
}
