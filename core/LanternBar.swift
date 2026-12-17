/// INV-84. Compare the first all-happy tick with thresholds measured in
/// simulation ticks. Relax and fast-forward never re-price an award.
public struct HumanTiming: Decodable {
    public let ticks: Int
    public init(ticks: Int) { self.ticks = ticks }
}

public enum LanternGate: Decodable, Equatable, Sendable {
    case none
    case event(tick: Int)

    public static let frozenKey = CodingUserInfoKey(rawValue: "frozenLanternGate")
}

public struct LanternBar: Decodable {
    public enum Bronze: String, Decodable { case complete }
    public let bronze: Bronze
    public let silver, gold: HumanTiming

    public let gate: LanternGate

    private enum Keys: String, CodingKey { case bronze, silver, gold, gate }

    public init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        bronze = try fields.decode(Bronze.self, forKey: .bronze)
        silver = try fields.decode(HumanTiming.self, forKey: .silver)
        gold = try fields.decode(HumanTiming.self, forKey: .gold)
        if fields.contains(.gate) {
            gate = try fields.decode(LanternGate.self, forKey: .gate)
        } else if let key = LanternGate.frozenKey, let frozen = decoder.userInfo[key] as? LanternGate {
            gate = frozen
        } else {
            gate = .none
        }
    }

    /// Called only after duration, both thresholds and every change are bounded.
    func validate(changes: [Int]) throws {
        let nearby = changes.filter { abs($0 - gold.ticks) <= 1 || abs($0 - silver.ticks) <= 1 }
        switch gate {
        case .none:
            guard nearby.isEmpty else { throw StageError.invalidRule }
        case .event(let tick):
            guard nearby == [tick] else { throw StageError.invalidRule }
        }
    }

    /// The calibrated persona samples after its wait loop. This identifies
    /// the inclusive cutoff one tick after the scripted change.
    public var includesChange: Bool {
        guard case .event(let tick) = gate else { return false }
        return gold.ticks > 0 && gold.ticks - 1 == tick
    }

    public init(silver: Int, gold: Int) {
        gate = .none
        bronze = .complete
        self.silver = HumanTiming(ticks: silver)
        self.gold = HumanTiming(ticks: gold)
    }

    public func award(firstHappy: Int?) -> Int {
        guard let tick = firstHappy, tick >= 0 else { return 1 }
        if tick <= gold.ticks { return 3 }
        return tick <= silver.ticks ? 2 : 1
    }
}
