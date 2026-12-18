public enum Species: Int, CaseIterable, Codable {
    case cat, owl, parrot, skunk, bunny, duckling, parentDuck, dog
}

public struct SeatID: Hashable, Codable, Sendable {
    public let raw: Int
    public init(_ raw: Int) { self.raw = raw }
}
public enum Location: Equatable { case seated(SeatID), waiting, departed }
public enum InputEvent: Codable, Equatable {
    case drop(Species, SeatID), cancel(Species), retarget(Species, SeatID), confirm(Species), outside, undo
}
public struct Command: Codable, Equatable {
    public let tick: Int
    public let event: InputEvent
    public init(tick: Int, event: InputEvent) { self.tick = tick; self.event = event }
}
public enum Validation: Error { case timing, version, input }
public struct Tuning: Codable, Equatable {
    public let bufferTicks, confirmTicks, cancelTicks, seatGraceTicks, animTicks: Int
    public let append: Bool
    public init() {
        bufferTicks = Ride.bufferTicks
        confirmTicks = Ride.confirmTicks
        cancelTicks = Ride.cancelTicks
        seatGraceTicks = Ride.seatGraceTicks
        animTicks = Ride.animTicks
        append = false
    }
    public init(
        bufferTicks: Int, confirmTicks: Int, cancelTicks: Int, seatGraceTicks: Int, animTicks: Int,
        append: Bool = false
    ) throws {
        guard [bufferTicks, confirmTicks, cancelTicks, seatGraceTicks].allSatisfy({ (1...30).contains($0) }),
            animTicks > max(confirmTicks, cancelTicks), animTicks <= Ride.maxLatencyTicks
        else { throw Validation.timing }
        self.bufferTicks = bufferTicks
        self.confirmTicks = confirmTicks
        self.cancelTicks = cancelTicks
        self.seatGraceTicks = seatGraceTicks
        self.animTicks = animTicks
        self.append = append
    }
    public init(from decoder: Decoder) throws {
        let d = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            bufferTicks: d.decode(Int.self, forKey: .bufferTicks),
            confirmTicks: d.decode(Int.self, forKey: .confirmTicks),
            cancelTicks: d.decode(Int.self, forKey: .cancelTicks),
            seatGraceTicks: d.decode(Int.self, forKey: .seatGraceTicks),
            animTicks: d.decode(Int.self, forKey: .animTicks),
            append: d.decode(Bool.self, forKey: .append))
    }
}

public struct RNG {
    private var value: UInt64
    public init(seed: UInt64) {
        value = seed &+ 0x853c49e6748fea9b
        _ = draw()
    }
    private mutating func draw() -> UInt32 {
        let old = value
        value = old &* 6364136223846793005 &+ 1442695040888963407
        let x = UInt32(truncatingIfNeeded: ((old >> 18) ^ old) >> 27)
        let r = Int(old >> 59)
        return (x >> r) | (x << ((32 - r) & 31))
    }
    public mutating func next(_ upper: Int) -> Int { upper > 0 ? Int(draw()) % upper : 0 }
}

public struct Metrics: Codable, Equatable {
    public internal(set) var committed = 0, queued = 0, retargeted = 0, cancelled = 0, guardRejected = 0
    public internal(set) var undos = 0, outside = 0, drops = 0, maxLatency = 0, happyTicks = 0, expired = 0
}

public struct Move: Equatable {
    public let mover: Species, from: SeatID, to: SeatID, displaced: Species?
    init?(_ mover: Species, to: SeatID, in seating: Seating) {
        guard seating.graph.contains(to), let from = seating.seat(of: mover), from != to
        else {
            return nil
        }
        self.mover = mover; self.from = from; self.to = to
        displaced = seating.occupant(to)
    }
    public func touches(_ who: Species) -> Bool { mover == who || displaced == who }
    func conflicts(_ other: Move) -> Bool {
        other.from == from || other.to == to || other.from == to || other.to == from
    }
}
public struct Swap {
    public let move: Move, released: Int
    public internal(set) var confirmed = false
    enum Phase { case pending, committing }
    var phase = Phase.pending
    public var committing: Bool { phase == .committing }
}
struct Intent { let who: Species, to: SeatID, at: Int, ready: Int }
public enum Change: Int, Codable {
    case sunLeft, sunRight, frontNoise, rearNoise, dogOff, dogOn, skunkOff, skunkOn, openSky
    case expressStop, rushCounter
    public var rider: Species? {
        switch self {
        case .dogOff, .dogOn: return .dog
        case .skunkOff, .skunkOn: return .skunk
        case .sunLeft, .sunRight: return .cat
        case .frontNoise, .rearNoise: return .owl
        case .openSky, .expressStop, .rushCounter: return nil
        }
    }
}
public struct Stop: Codable {
    public let at: Int, change: Change
    public let cue: WorldCue?

    public init(at: Int, change: Change, cue: WorldCue? = nil) {
        self.at = at
        self.change = change
        self.cue = cue
    }
}
