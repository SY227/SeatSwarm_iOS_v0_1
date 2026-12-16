enum Priority { case player, system }
extension State {
    /// At a due change, a stream of replacement touches must not restart
    /// the same animation indefinitely. New affected drops wait in the FIFO.
    private func needsEvent(_ m: Move) -> Bool {
        guard cursor < stage.events.count else { return false }
        let stop = stage.events[cursor]
        guard tick >= stop.at, !stop.change.isTransit else { return false }
        if let who = stop.change.rider { return m.touches(who) }
        return m.touches(.owl) || m.touches(.cat)
    }

    mutating func interrupt(_ rider: Species, priority: Priority) {
        guard priority == .system else { return }
        let before = swaps.count
        swaps.removeAll { $0.move.touches(rider) }
        metrics.cancelled += before - swaps.count
    }

    mutating func handle(_ input: InputEvent) {
        switch input {
        case .outside: metrics.drops += 1; metrics.outside += 1
        case .undo: restore()
        case .cancel(let who):
            intents.removeAll { $0.who == who }
            guard let i = swaps.firstIndex(where: { $0.move.mover == who }),
                tick - swaps[i].released <= tuning.cancelTicks
            else { return }
            swaps.remove(at: i); metrics.cancelled += 1
        case .confirm(let who):
            if let i = swaps.firstIndex(where: { $0.move.mover == who }),
                tick - swaps[i].released <= tuning.confirmTicks
            {
                swaps[i].confirmed = true
            }
        case .retarget(let who, let to):
            guard let i = swaps.firstIndex(where: { $0.move.mover == who }),
                tick - swaps[i].released <= tuning.confirmTicks,
                archived?.didHold(to) != true, let m = Move(who, to: to, in: seating),
                !swaps.indices.contains(where: { $0 != i && swaps[$0].move.conflicts(m) })
            else { return }
            swaps[i] = Swap(move: m, released: swaps[i].released, confirmed: true)
            metrics.retargeted += 1
        case .drop(let who, let to):
            metrics.drops += 1
            guard archived?.didHold(to) != true, let m = Move(who, to: to, in: seating) else { return }
            // Conflicts in the interruptible period replace an older intent. Once
            // the two grace windows close the request can only wait or expire.
            let window = max(tuning.cancelTicks, tuning.confirmTicks)
            let busy = swaps.contains {
                $0.move.conflicts(m) && (tuning.append || tick - $0.released > window)
            }
            let taken = m.displaced != nil && tick - recent[to.raw] <= tuning.seatGraceTicks
            if !tuning.append { intents.removeAll { $0.who == who || $0.to == to } }
            if busy || taken || needsEvent(m) {
                if intents.count < graph.count {
                    intents.append(Intent(who: who, to: to, at: tick, ready: tick + (taken ? 1 : 0)))
                } else {
                    metrics.expired += 1
                }
                return
            }
            let before = swaps.count
            swaps.removeAll { $0.move.conflicts(m) }
            metrics.cancelled += before - swaps.count
            queue(m, at: tick)
        }
    }
    private mutating func queue(_ move: Move, at: Int) {
        let request = Swap(move: move, released: at)
        swaps.append(request)
        metrics.queued += 1
    }
    mutating func drain() {
        var i = 0
        while i < swaps.count {
            let age = tick - swaps[i].released
            if age >= tuning.animTicks {
                let ready = swaps.remove(at: i)
                finish(ready)
            } else {
                if age > max(tuning.confirmTicks, tuning.cancelTicks) { swaps[i].phase = .committing }
                i += 1
            }
        }
        if undoPending && !swaps.contains(where: { $0.committing }) { restore() }
        i = 0
        while i < intents.count {
            let next = intents[i]
            guard tick - next.at <= tuning.bufferTicks,
                let m = Move(next.who, to: next.to, in: seating)
            else {
                intents.remove(at: i); metrics.expired += 1; continue
            }
            if tick >= next.ready && !needsEvent(m) && !swaps.contains(where: { $0.move.conflicts(m) }) {
                intents.remove(at: i)
                queue(m, at: next.at)
            } else {
                i += 1
            }
        }
    }
}

extension State {
    /// A second touch belongs to a pending swap only if it starts on that
    /// swap. A neighboring passenger may begin a second independent gesture.
    public func retouch(at point: SeatID?) -> Species? {
        guard let point else { return nil }
        return swaps.last(where: { swap in
            tick + 1 - swap.released <= tuning.cancelTicks
                && (swap.move.from == point || swap.move.to == point)
        })?.move.mover
    }
}
