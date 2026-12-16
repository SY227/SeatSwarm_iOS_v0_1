#if SWIFT_PACKAGE
    import SeatCore
#endif

/// A gesture can include a retarget or several buffered drops. Undo takes
/// the whole burst back to its last quiet tick. Saving only the seats would
/// lose the world clock, score, guard, queues and settle progress.
public struct RideHistory {
    private struct Point {
        let state: State
        let rules: RideRules
    }
    private var previous = [Point]()
    private var candidate: Point?
    public var depth: Int { previous.count }
    public init() {}

    public mutating func willStep(_ inputs: [InputEvent], state: State, rules: RideRules) {
        if !inputs.isEmpty && state.swaps.isEmpty && state.buffered.isEmpty
            && inputs.contains(where: {
                if case .drop = $0 { return true }; return false
            })
        {
            candidate = Point(state: state, rules: rules)
        }
    }

    public mutating func didStep(_ state: State) {
        if !state.lastCommits.isEmpty, let candidate {
            previous.append(candidate)
            if previous.count > 32 { previous.removeFirst() }
            self.candidate = nil
        }
        if candidate != nil && state.swaps.isEmpty && state.buffered.isEmpty { candidate = nil }
    }

    /// The remaining trace is the exact replay prefix used by checkpoint recovery.
    public mutating func rewind(commands: inout [Command]) -> (State, RideRules)? {
        guard let point = previous.popLast() else { return nil }
        candidate = nil
        while let last = commands.last, last.tick > point.state.tick { commands.removeLast() }
        return (point.state, point.rules)
    }
}
