extension Replay {
    /// Rebuild private state through the same tick boundary as a live ride.
    /// This retains undo history, pending commits, the buffered input FIFO and
    /// the seed-derived scenery without a second, writable State wire format.
    public func reconstructed(
        stage: StageDefinition, before: (State, [InputEvent]) -> Void = { _, _ in },
        observe: (State) -> Void
    ) throws -> State {
        try validate(stage: stage)
        var room = State(
            stage: stage, seed: seed, tuning: tuning, commitGuard: commitGuard,
            exteriorSystemic: exteriorSystemic ?? true)
        var index = 0
        var events = [InputEvent]()
        while room.tick < ticks {
            events.removeAll(keepingCapacity: true)
            while index < inputs.count && inputs[index].tick == room.tick + 1 {
                events.append(inputs[index].event)
                index += 1
            }
            if !events.isEmpty { before(room, events) }
            room.advance(events)
            observe(room)
        }
        return room
    }
}
