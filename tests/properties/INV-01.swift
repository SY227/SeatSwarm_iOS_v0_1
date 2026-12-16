@testable import SeatCore

extension Audit {
    static func noDoubleOccupancy(_ state: State) -> Bool {
        let riders = state.graph.ids.compactMap { state.seating.occupant($0) }
        let locations = animals.compactMap { state.seating.seat(of: $0) }
        return Set(riders).count == riders.count && Set(locations).count == locations.count
    }
}
