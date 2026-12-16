@testable import SeatCore

extension Audit {
    static func allSlotsActive(_ state: State) -> Bool {
        let slots = state.venueLayout.slots
        return slots.count == state.graph.count && slots.indices.allSatisfy { slots[$0].id.raw == $0 }
    }
}
