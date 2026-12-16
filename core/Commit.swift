/// Inverse tables are changed in one transaction. A reserved cushion belongs to a
/// rider who has stepped off the bus and is unavailable until they reboard.
public struct Seating: Equatable {
    public let graph: SeatGraph
    private let excluded: [Int]
    private var places: [Species?]
    private var locations: [Location]
    private var reserved: (Species, SeatID)?
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.places == rhs.places && lhs.excluded == rhs.excluded && lhs.graph == rhs.graph
            && lhs.locations == rhs.locations && lhs.reserved?.0 == rhs.reserved?.0
            && lhs.reserved?.1 == rhs.reserved?.1
    }
    init(seed: UInt64, stage: StageDefinition) {
        graph = stage.graph; excluded = stage.reserved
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
    public func locked(_ seat: SeatID) -> Bool {
        !graph.contains(seat) || reserved?.1 == seat || excluded.contains(seat.raw)
    }
    fileprivate func exchanged(_ move: Move) -> Seating {
        var result = self
        result.places.swapAt(move.from.raw, move.to.raw)
        result.locations[move.mover.rawValue] = .seated(move.to)
        if let other = move.displaced { result.locations[other.rawValue] = .seated(move.from) }
        return result
    }
    fileprivate mutating func leave(_ rider: Species) {
        guard let id = seat(of: rider), reserved == nil else { return }
        places[id.raw] = nil
        locations[rider.rawValue] = .departed
        reserved = (rider, id)
    }
    fileprivate mutating func wait(_ rider: Species) {
        if reserved?.0 == rider { locations[rider.rawValue] = .waiting }
    }
    fileprivate mutating func board(_ rider: Species) {
        guard let (who, id) = reserved, rider == who else { return }
        places[id.raw] = rider
        locations[rider.rawValue] = .seated(id)
        reserved = nil
    }
    public var key: UInt64 {
        var v: UInt64 = 0
        for species in places { v = (v << 4) | UInt64((species?.rawValue ?? -1) + 1) }
        return v
    }
}

extension State {
    public func canMove(_ who: Species, to: SeatID) -> Bool {
        projected(who, to: to) != nil
    }
    public func projected(_ who: Species, to: SeatID) -> State? {
        guard let move = Move(who, to: to, in: seating) else { return nil }
        var result = self
        result.seating = seating.exchanged(move)
        result.evaluateRoom()
        if commitGuard {
            guard result.score >= score, result.satisfaction(who) >= satisfaction(who) else { return nil }
            if let other = move.displaced, result.satisfaction(other) < satisfaction(other) { return nil }
        }
        return result
    }
    mutating func finish(_ swap: Swap) {
        let m = swap.move
        guard Move(m.mover, to: m.to, in: seating) == m else {
            metrics.cancelled += 1
            return
        }
        guard let after = projected(m.mover, to: m.to) else { metrics.guardRejected += 1; return }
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
            seating.leave(who)
        case .dogOn, .skunkOn:
            if warningOnly { seating.wait(who) } else { seating.board(who) }
        default: break
        }
    }
}
