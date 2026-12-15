public struct State {
    public static let duration = Ride.duration
    public static let fullScore = 65535
    public let seed: UInt64, tuning: Tuning, commitGuard: Bool
    public internal(set) var tick = 0, seating: Seating
    public internal(set) var score = 0, happy = false
    public internal(set) var swaps: [Swap] = []
    public internal(set) var metrics = Metrics()
    public internal(set) var lastCommits: [Move] = []
    public internal(set) var sun: Int?, noisyRow: Int?
    public internal(set) var warning: Change?, event: Change?
    public var disruption: Bool { event != nil }
    public var buffered: [Species] { intents.map(\.who) }
    public var ended: Bool { tick >= Self.duration }
    var feelings = Array(repeating: UInt16(0), count: 8)
    var intents: [Intent] = []
    var history: [Seating] = []
    var recent = Array(repeating: -100, count: 10)
    var cursor = 0
    var lastChange = -Ride.perCharTicks
    var undoPending = false
    public init(seed: UInt64 = 227, tuning: Tuning = Tuning(), commitGuard: Bool = true) {
        self.seed = seed; self.tuning = tuning; self.commitGuard = commitGuard
        seating = Seating(seed: seed)
        evaluateRoom()
    }
    public mutating func advance(_ inputs: [InputEvent] = []) {
        guard !ended else { return }
        tick += 1
        event = nil
        if !lastCommits.isEmpty { lastCommits.removeAll(keepingCapacity: true) }
        if cursor < Ride.events.count {
            let stop = Ride.events[cursor]
            if tick == stop.at - Ride.telegraphTicks {
                warning = stop.change
                transit(stop.change, warningOnly: true)
            }
            if tick >= stop.at && stop.change.isTransit { apply(stop.change) }
        }
        for input in inputs { handle(input) }
        if !swaps.isEmpty || !intents.isEmpty || undoPending { drain() }
        if cursor < Ride.events.count {
            let stop = Ride.events[cursor]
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
            metrics.cancelled += swaps.count
            swaps.removeAll()
            intents.removeAll()
        }
        assert(violations().isEmpty)
    }
    private mutating func apply(_ change: Change) {
        switch change {
        case .sunLeft: sun = 0
        case .sunRight: sun = 4
        case .frontNoise: noisyRow = 0
        case .rearNoise: noisyRow = 1
        case .openSky: noisyRow = nil; sun = nil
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
        for seat in SeatID.all {
            guard let who = seating.occupant(seat) else { continue }
            let bit = 1 << who.rawValue
            if seen & bit != 0 { issues.append("INV-01") }
            seen |= bit
            if seating.seat(of: who) != seat { issues.append("INV-02") }
            if seating.locked(seat) { issues.append("INV-04") }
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
        case .dogOff, .dogOn, .skunkOff, .skunkOn: return true;
        default: return false
        }
    }
}
