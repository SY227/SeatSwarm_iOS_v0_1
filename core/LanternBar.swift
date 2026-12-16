/// INV-84. Compare the first all-happy tick with thresholds measured in
/// simulation ticks. Relax and fast-forward never re-price an award.
public struct HumanTiming: Decodable {
    public let ticks: Int
    public init(ticks: Int) { self.ticks = ticks }
}

public struct LanternBar: Decodable {
    public enum Bronze: String, Decodable { case complete }
    public let bronze: Bronze
    public let silver, gold: HumanTiming

    public init(silver: Int, gold: Int) {
        bronze = .complete
        self.silver = HumanTiming(ticks: silver)
        self.gold = HumanTiming(ticks: gold)
    }

    public func award(firstHappy: Int?) -> Int {
        guard let tick = firstHappy, tick >= 0 else { return 1 }
        if tick <= gold.ticks { return 3 }
        return tick <= silver.ticks ? 2 : 1
    }

    // S-G candidate A scales active time by 3/2, retaining the original
    // percentage thresholds. Candidate B rewards a solved board in par + 2.
    public static func stretched(happy: Int, elapsed: Int, target: LanternTargets) -> Int {
        let comfort = 2 * happy + elapsed
        if 100 * comfort >= 3 * elapsed * target.gold { return 3 }
        return 100 * comfort >= 3 * elapsed * target.silver ? 2 : 1
    }

    public static func byMoves(swaps: Int, target: LanternTargets) -> Int {
        swaps <= target.moves + 2 ? 3 : 2
    }
}
