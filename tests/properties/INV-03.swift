@testable import SeatCore

extension Audit {
    static func everyCharacterPlaced(_ state: State) -> Bool {
        for who in animals {
            switch state.seating.location(who) {
            case .seated(let seat):
                if state.seating.seat(of: who) != seat { return false }
            case .waiting, .departed:
                if state.seating.seat(of: who) != nil { return false }
            }
        }
        for swap in state.swaps {
            let move = swap.move
            if state.seating.occupant(move.from) != move.mover
                || state.seating.occupant(move.to) != move.displaced
            {
                return false
            }
        }
        return true
    }
}
