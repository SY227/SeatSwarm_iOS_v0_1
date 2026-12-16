@testable import SeatCore

extension Audit {
    static func commitIsLocal(_ before: State, _ after: State) -> Bool {
        // System moves and undo have different contracts.
        guard !after.disruption, before.metrics.undos == after.metrics.undos else { return true }
        guard after.lastCommits.count == after.metrics.committed - before.metrics.committed else {
            return false
        }
        if after.lastCommits.isEmpty { return before.occupants == after.occupants }
        var expected = before.occupants
        for move in after.lastCommits {
            guard before.graph.ids.contains(move.from), before.graph.ids.contains(move.to),
                move.from != move.to,
                expected[move.from.raw] == move.mover, expected[move.to.raw] == move.displaced
            else { return false }
            expected.swapAt(move.from.raw, move.to.raw)
        }
        return expected == after.occupants
    }
}
