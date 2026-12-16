/// Iterative deepening over unique physical exchanges. The key is a base-16
/// representation of the ten seats. Nothing else changes in the frozen search.
public enum Solver {
    public static func path(_ s: State, depth: Int = 3, happy: Bool = true) -> [Move]? {
        if happy && s.happy { return [] }
        guard depth > 0 else { return nil }
        let target = s.score
        var seen = [UInt64: Int]()
        func visit(_ bus: State, _ left: Int) -> [Move]? {
            let key = bus.seating.key
            if (seen[key] ?? 0) >= left { return nil }
            seen[key] = left
            var next = [(Move, State)]()
            for rider in Species.allCases {
                guard let id = bus.seating.seat(of: rider) else { continue }
                for dest in bus.graph.ids {
                    if dest.raw < id.raw && bus.seating.occupant(dest) != nil { continue }
                    guard let m = Move(rider, to: dest, in: bus.seating),
                        let p = bus.projected(rider, to: dest)
                    else { continue }
                    if happy ? p.happy : (p.score > target) { return [m] }
                    if left > 1 { next.append((m, p)) }
                }
            }
            for (m, p) in next.sorted(by: { $0.1.score > $1.1.score }) {
                if let route = visit(p, left - 1) { return [m] + route }
            }
            return nil
        }
        for budget in 1...min(depth, 4) {
            if let found = visit(s, budget) { return found }
        }
        return nil
    }
}
