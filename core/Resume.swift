extension Replay {
    /// A Build 5 prefix is replayed under its recorded rules once. Its verified
    /// state then crosses into the current graph at the checkpoint boundary.
    public func reconstructed(
        stage: StageDefinition, prior: StageDefinition? = nil, oldMask: [Int] = [],
        observeTransferred: Bool = false,
        before: (State, [InputEvent]) -> Void = { _, _ in },
        observe: (State) -> Void
    ) throws -> State {
        try validate(stage: stage)
        let opening: StageDefinition
        if let handoffTick {
            guard let prior, prior.id == stage.id, prior.venue == stage.venue,
                handoffTick < prior.duration
            else { throw Validation.version }
            opening = prior
        } else {
            opening = stage
        }
        var room = State(
            stage: opening, seed: seed, tuning: tuning, commitGuard: commitGuard,
            exteriorSystemic: exteriorSystemic ?? true)
        if needsArchive { room.archived = ReplayRules(guarded: commitGuard, mask: oldMask) }
        if handoffTick == 0 { room = try room.transferred(to: stage) }
        var index = 0
        var events = [InputEvent]()
        while room.tick < ticks {
            events.removeAll(keepingCapacity: true)
            while index < inputs.count && inputs[index].tick == room.tick + 1 {
                let event = inputs[index].event
                switch event {
                case .drop(_, let target), .retarget(_, let target):
                    guard room.graph.contains(target) else { throw Validation.input }
                default: break
                }
                events.append(event)
                index += 1
            }
            if !events.isEmpty { before(room, events) }
            room.advance(events)
            if room.tick == handoffTick {
                // Rules and Undo observe the last recorded tick as it played.
                // Hash verification sees the saved state after migration.
                if !observeTransferred { observe(room) }
                room = try room.transferred(to: stage)
                if observeTransferred { observe(room) }
            } else {
                observe(room)
            }
        }
        return room
    }
}

extension State {
    private func seats(in destination: StageDefinition) -> [SeatID: SeatID] {
        var result = [SeatID: SeatID]()
        for id in graph.ids {
            let from = graph[id]
            result[id] = destination.graph.ids.first { next in
                let to = destination.graph[next]
                return to.x == from.x && to.y == from.y
            }
        }
        return result
    }

    public func translated(_ pending: [InputEvent], to destination: StageDefinition) -> [InputEvent] {
        let map = seats(in: destination)
        return pending.map { input in
            switch input {
            case .drop(let rider, let id): return map[id].map { .drop(rider, $0) } ?? .outside
            case .retarget(let rider, let id): return map[id].map { .retarget(rider, $0) } ?? .outside
            default: return input
            }
        }
    }

    /// Build the current schedule through normal ticks. Only a checked
    /// archive may transfer its placement, counters and in-flight gestures.
    public func transferred(to destination: StageDefinition) throws -> State {
        guard archived != nil, stage.id == destination.id, stage.venue == destination.venue,
            stage.cast == destination.cast, tick < destination.duration
        else { throw Validation.version }
        let map = seats(in: destination)
        var result = State(
            stage: destination, seed: seed, tuning: tuning, commitGuard: commitGuard,
            exteriorSystemic: exteriorSystemic)
        while result.tick < tick { result.advance() }
        guard result.phase == phase, result.cursor == cursor else { throw Validation.version }
        result.handoffTick = tick
        result.seating = try seating.migrated(to: destination, map: map)
        result.history = try history.map { try $0.migrated(to: destination, map: map) }
        result.metrics = metrics
        result.undoPending = undoPending
        for (source, target) in map { result.recent[target.raw] = recent[source.raw] }
        result.swaps = try swaps.map { pending in
            guard let target = map[pending.move.to],
                let move = Move(pending.move.mover, to: target, in: result.seating)
            else { throw Validation.input }
            return Swap(
                move: move, released: pending.released, confirmed: pending.confirmed, phase: pending.phase)
        }
        result.intents = try intents.map { intent in
            guard let target = map[intent.to] else { throw Validation.input }
            return Intent(who: intent.who, to: target, at: intent.at, ready: intent.ready)
        }
        result.evaluateRoom()
        guard result.violations().isEmpty else { throw Validation.input }
        return result
    }
}
