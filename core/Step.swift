public struct State {
    public static let duration = Ride.duration
    public static let fullScore = 65535
    public let stage: StageDefinition
    public let exteriorSystemic: Bool
    public let scenicOffset: Int
    public var venueLayout: VenueLayout { graph.venueLayout }
    var archived: ReplayRules?
    public internal(set) var handoffTick: Int?
    public internal(set) var lastMoods: [Mood] = []
    public var graph: SeatGraph { stage.graph }
    public private(set) var phase = 0
    public var exterior: Segment { stage.timeline[phase] }
    public var upcoming: Segment? {
        guard phase + 1 < stage.timeline.count else { return nil }
        let next = stage.timeline[phase + 1]
        return next.at - tick <= Ride.telegraphTicks ? next : nil
    }
    public let seed: UInt64, tuning: Tuning, commitGuard: Bool
    public internal(set) var tick = 0, seating: Seating
    public internal(set) var score = 0, happy = false
    public internal(set) var swaps: [Swap] = []
    public internal(set) var metrics = Metrics()
    public internal(set) var lastCommits: [Move] = []
    public internal(set) var sun: Int?, noisyRow: Int?
    public internal(set) var warning: Change?, event: Change?
    public var disruption: Bool { event != nil || (phase > 0 && exterior.at == tick) }
    public var buffered: [Species] { intents.map(\.who) }
    public var ended: Bool { tick >= stage.duration }
    var feelings = Array(repeating: UInt16(0), count: 8)
    var intents: [Intent] = []
    var history: [Seating] = []
    var recent: [Int]
    var cursor = 0
    var lastChange = -Ride.perCharTicks
    var undoPending = false
    public init(seed: UInt64 = 227, tuning: Tuning = Tuning(), commitGuard: Bool = true) {
        self.init(stage: .legacy, seed: seed, tuning: tuning, commitGuard: commitGuard)
    }
    public init(
        stage: StageDefinition, seed: UInt64 = 227, tuning: Tuning = Tuning(), commitGuard: Bool = true,
        exteriorSystemic: Bool = true
    ) {
        self.stage = stage; self.exteriorSystemic = exteriorSystemic
        var rng = RNG(seed: seed ^ stage.fingerprint)
        scenicOffset = rng.next(1024)
        recent = Array(repeating: -100, count: stage.graph.count)
        self.seed = seed; self.tuning = tuning; self.commitGuard = commitGuard
        seating = Seating(seed: seed, stage: stage)
        evaluateRoom()
    }
    public mutating func advance(_ inputs: [InputEvent] = []) {
        guard !ended else { return }
        tick += 1
        event = nil
        if !lastCommits.isEmpty { lastCommits.removeAll(keepingCapacity: true) }
        if !lastMoods.isEmpty { lastMoods.removeAll(keepingCapacity: true) }
        // Settle any accepted release before a passenger can leave or the
        // weather can change its meaning. New input sees the new board.
        let changeDue = cursor < stage.events.count && stage.events[cursor].at == tick
        let exteriorDue = phase + 1 < stage.timeline.count && tick == stage.timeline[phase + 1].at
        // Classic rides also need a stable board for arrivals, since
        // a pending release may be aimed at the nearest empty slot.
        let returning = changeDue && [Change.dogOn, .skunkOn].contains(stage.events[cursor].change)
        var consumed: Int?
        if archived == nil && (returning || (stage.id != 0 && (changeDue || exteriorDue))) {
            settleReleases()
            if changeDue && stage.id != 0 {
                consumed = lastRelease(inputs, before: stage.events[cursor].change)
            }
        }
        if exteriorDue {
            // A simultaneous scenery and stop change is atomic for player inputs.
            for rider in stage.cast where rules(rider).contains(where: { $0.preference.family == .view }) {
                interrupt(rider, priority: .system)
            }
            phase += 1
            history.removeAll()
            evaluateRoom()
        }
        if cursor < stage.events.count {
            let stop = stage.events[cursor]
            if tick == stop.at - Ride.telegraphTicks {
                warning = stop.change
                transit(stop.change, warningOnly: true)
            }
            if tick >= stop.at && (stop.change.isTransit || stage.id != 0) {
                if stage.id != 0 && !stop.change.isTransit {
                    for who in stage.cast
                    where who == stop.change.rider || stop.change == .openSky
                        || rules(who).contains(where: { $0.preference == .likesNoise })
                    {
                        interrupt(who, priority: .system)
                    }
                }
                apply(stop.change)
            }
        }
        for index in inputs.indices where index != consumed { handle(inputs[index]) }
        if !swaps.isEmpty || !intents.isEmpty || undoPending { drain() }
        if cursor < stage.events.count {
            let stop = stage.events[cursor]
            if tick >= stop.at && !stop.change.isTransit && tick - lastChange >= Ride.perCharTicks {
                let blocked = swaps.contains { swap in
                    if let rider = stop.change.rider { return swap.move.touches(rider) }
                    return swap.move.touches(.owl) || swap.move.touches(.cat)
                }
                if !blocked { apply(stop.change) }
            }
        }
        if happy { metrics.happyTicks += 1 }
        if ended {
            if stage.id != 0 && archived == nil { settleReleases() }
            metrics.cancelled += swaps.count
            swaps.removeAll()
            intents.removeAll()
        }
        assert(violations().isEmpty)
    }
    /// A release made on the last displayed frame still belongs to the
    /// departing rider. Land it before removing that rider from the room.
    private mutating func lastRelease(_ inputs: [InputEvent], before change: Change) -> Int? {
        guard change == .dogOff || change == .skunkOff else { return nil }
        for index in inputs.indices.reversed() {
            guard case .drop(let who, let slot) = inputs[index], who == change.rider,
                let move = Move(who, to: slot, in: seating)
            else { continue }
            metrics.drops += 1
            metrics.queued += 1
            finish(Swap(move: move, released: tick))
            return index
        }
        return nil
    }

    private mutating func settleReleases() {
        while !swaps.isEmpty {
            let pending = swaps.removeFirst()
            finish(pending)
        }
    }
    private mutating func apply(_ change: Change) {
        switch change {
        case .sunLeft: sun = 0
        case .sunRight: sun = graph.seats.map(\.column).max()
        case .frontNoise: noisyRow = 0
        case .rearNoise: noisyRow = 1
        case .openSky: noisyRow = nil; sun = nil
        case .expressStop, .rushCounter: applyRemix(change)
        default:
            if sun != nil { interrupt(.cat, priority: .system) }
            transit(change)
        }
        history.removeAll()
        lastChange = tick
        cursor += 1
        warning = nil
        event = change
        evaluateRoom()
    }
    public func violations() -> [String] {
        var issues = [String]()
        var seen = 0
        for seat in graph.ids {
            guard let who = seating.occupant(seat) else { continue }
            let bit = 1 << who.rawValue
            if seen & bit != 0 { issues.append("INV-01") }
            seen |= bit
            if seating.seat(of: who) != seat { issues.append("INV-02") }
            if graph.venueLayout.slots[seat.raw].id != seat { issues.append("INV-04") }
        }
        for who in Species.allCases {
            if (seen & (1 << who.rawValue) != 0) != (seating.seat(of: who) != nil) { issues.append("INV-03") }
        }
        var seats = 0
        for swap in swaps {
            let m = swap.move
            let bits = (1 << m.from.raw) | (1 << m.to.raw)
            if seats & bits != 0 { issues.append("INV-05") }
            seats |= bits
            if Move(m.mover, to: m.to, in: seating) != m { issues.append("INV-08") }
            if tick - swap.released > Ride.maxLatencyTicks { issues.append("INV-09") }
        }
        if intents.contains(where: { tick - $0.at > tuning.bufferTicks }) { issues.append("INV-10") }
        return issues
    }
}
extension Change {
    public var isTransit: Bool {
        switch self {
        case .dogOff, .dogOn, .skunkOff, .skunkOn, .expressStop: return true;
        default: return false
        }
    }
}
