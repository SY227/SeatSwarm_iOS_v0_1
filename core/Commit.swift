/// Every point in the graph is available to the player. Departure removes a
/// rider from both inverse tables, leaving an ordinary empty slot.
public struct Seating: Equatable {
    public let graph: SeatGraph
    private var places: [Species?]
    private var locations: [Location]

    init(seed: UInt64, stage: StageDefinition) {
        graph = stage.graph
        var layout = stage.initial
        if stage.id == 0 && seed != 227 {
            var rng = RNG(seed: seed)
            if rng.next(2) == 1 {
                layout = Array(layout.prefix(Ride.columns).reversed()) + layout.suffix(Ride.columns)
            }
            if rng.next(2) == 1 {
                layout = Array(layout.prefix(Ride.columns)) + layout.suffix(Ride.columns).reversed()
            }
            if rng.next(2) == 1 {
                layout.swapAt(Ride.columns / 2, layout.firstIndex(of: .dog) ?? Ride.columns / 2)
            }
        }
        places = layout
        locations = Array(repeating: .departed, count: Species.allCases.count)
        for (n, rider) in layout.enumerated() {
            if let rider { locations[rider.rawValue] = .seated(SeatID(n)) }
        }
    }
    public func occupant(_ at: SeatID) -> Species? { graph.contains(at) ? places[at.raw] : nil }
    public func location(_ who: Species) -> Location { locations[who.rawValue] }
    public func seat(of who: Species) -> SeatID? {
        if case .seated(let seat) = location(who) { return seat }
        return nil
    }
    fileprivate func exchanged(_ move: Move) -> Seating {
        var result = self
        result.places.swapAt(move.from.raw, move.to.raw)
        result.locations[move.mover.rawValue] = .seated(move.to)
        if let other = move.displaced { result.locations[other.rawValue] = .seated(move.from) }
        return result
    }
    fileprivate mutating func leave(_ rider: Species) {
        guard let id = seat(of: rider) else { return }
        places[id.raw] = nil
        locations[rider.rawValue] = .departed
    }
    fileprivate mutating func wait(_ rider: Species) {
        if location(rider) == .departed { locations[rider.rawValue] = .waiting }
    }
    func firstFreeFromDoor() -> SeatID? {
        func distance(_ id: SeatID) -> Int {
            let seat = graph[id]
            if let doors = graph.layout?.doors {
                return doors.map { $0.distanceSquared(to: seat) }.min() ?? Int.max
            }
            let x = seat.x - Ride.door[0], y = seat.y - Ride.door[1]
            return x * x + y * y
        }
        return graph.ids.filter { occupant($0) == nil }.min {
            (distance($0), $0.raw) < (distance($1), $1.raw)
        }
    }
    fileprivate mutating func board(_ rider: Species, at id: SeatID) {
        guard seat(of: rider) == nil, occupant(id) == nil else { return }
        places[id.raw] = rider
        locations[rider.rawValue] = .seated(id)
    }
    /// Preserve physical seat centres, including when deleting a slot changes
    /// the integer IDs of every seat after it.
    func migrated(to stage: StageDefinition, map: [SeatID: SeatID]) throws -> Seating {
        var result = Seating(seed: 227, stage: stage)
        result.places = Array(repeating: nil, count: stage.graph.count)
        result.locations = locations
        for source in graph.ids {
            guard let rider = occupant(source) else { continue }
            guard let target = map[source], result.occupant(target) == nil else { throw Validation.input }
            result.places[target.raw] = rider
            result.locations[rider.rawValue] = .seated(target)
        }
        return result
    }
    public var key: UInt64 {
        var v: UInt64 = 0
        for species in places { v = (v << 4) | UInt64((species?.rawValue ?? -1) + 1) }
        return v
    }
}

public enum Mood: Equatable { case better, same, worse }
public typealias Forecast = State
public enum DropOutcome { case lands(Forecast, Mood) }

extension State {
    /// The UI supplies a seated rider and a different slot. A stale or
    /// same-seat query is a neutral identity, never a fabricated exchange.
    public func drop(_ who: Species, on slot: SeatID) -> DropOutcome {
        guard let move = Move(who, to: slot, in: seating) else { return .lands(self, .same) }
        let result = forecast(move)
        return .lands(result, grade(move, result))
    }
    public func canMove(_ who: Species, to: SeatID) -> Bool {
        Move(who, to: to, in: seating) != nil
    }
    public func projected(_ who: Species, to: SeatID) -> State? {
        guard let move = Move(who, to: to, in: seating) else { return nil }
        return forecast(move)
    }
    private func forecast(_ move: Move) -> State {
        var result = self
        result.seating = seating.exchanged(move)
        result.evaluateRoom()
        return result
    }
    private func grade(_ move: Move, _ result: State) -> Mood {
        let who = move.mover
        guard result.score >= score, result.satisfaction(who) >= satisfaction(who) else { return .worse }
        if let other = move.displaced, result.satisfaction(other) < satisfaction(other) { return .worse }
        return result.score > score ? .better : .same
    }
    mutating func finish(_ swap: Swap) {
        let m = swap.move
        guard Move(m.mover, to: m.to, in: seating) == m else {
            metrics.cancelled += 1
            return
        }
        let after = forecast(m)
        let mood = grade(m, after)
        if archived?.rejects(mood) == true { metrics.guardRejected += 1; return }
        lastMoods.append(mood)
        history.append(seating)
        if history.count > 32 { history.removeFirst() }
        seating = after.seating
        feelings = after.feelings
        score = after.score
        happy = after.happy
        lastCommits.append(m)
        recent[m.to.raw] = tick
        recent[m.from.raw] = tick
        metrics.committed += 1
        metrics.maxLatency = max(metrics.maxLatency, tick - swap.released)
    }
    mutating func restore() {
        guard
            !swaps.contains(where: {
                $0.committing || tick - $0.released > max(tuning.confirmTicks, tuning.cancelTicks)
            })
        else { undoPending = true; return }
        metrics.cancelled += swaps.count
        swaps.removeAll()
        intents.removeAll()
        undoPending = false
        guard let prior = history.popLast() else { return }
        seating = prior
        if let warning { transit(warning, warningOnly: true) }
        metrics.undos += 1
        recent = Array(repeating: -100, count: graph.count)
        evaluateRoom()
    }
    mutating func transit(_ change: Change, warningOnly: Bool = false) {
        guard let who = change.rider else { return }
        switch change {
        case .dogOff, .skunkOff:
            guard !warningOnly else { return }
            let seat = seating.seat(of: who)
            interrupt(who, priority: .system)
            intents.removeAll { $0.who == who || $0.to == seat }
            archived?.returnSeat = seat
            seating.leave(who)
        case .dogOn, .skunkOn:
            if warningOnly {
                seating.wait(who)
            } else if let id = archived?.returnSeat ?? seating.firstFreeFromDoor() {
                seating.board(who, at: id)
                archived?.returnSeat = nil
            }
        default: break
        }
    }
}
