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
    private let migration: StageDefinition?
    public init(migration: StageDefinition? = nil) { self.migration = migration }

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
        guard let point = previous.last else { return nil }
        var room = point.state
        if let migration, room.handoffTick == nil {
            // Map the requested historical point only, without simulating up
            // to 32 old checkpoints on the first frame after a resume.
            guard let restored = try? room.transferred(to: migration) else { return nil }
            room = restored
        }
        previous.removeLast()
        candidate = nil
        while let last = commands.last, last.tick > room.tick { commands.removeLast() }
        return (room, point.rules)
    }
}
