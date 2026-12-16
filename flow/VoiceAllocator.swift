/// Pure admission and priority decisions. One device player per key. A
/// second stamp using the same key waits for that player to finish.
public struct VoiceAllocator {
    public enum Cue: Equatable {
        case rider(String), world(String), foley(String), stamp(String), swell

        public var name: String {
            switch self {
            case .rider(let name), .world(let name), .foley(let name), .stamp(let name): return name
            case .swell: return "happy"
            }
        }

        fileprivate var rank: Int {
            switch self {
            case .stamp: return 4
            case .swell: return 3
            case .rider: return 2
            case .world: return 1
            case .foley: return 0
            }
        }

        fileprivate var protected: Bool {
            switch self {
            case .stamp, .swell: return true
            case .rider, .world, .foley: return false
            }
        }

        fileprivate var ducks: Bool {
            switch self {
            case .rider, .stamp, .swell: return true
            case .world, .foley: return false
            }
        }
    }

    public static let attackMilliseconds = 46
    public let capacity: Int
    public private(set) var active: [Cue] = []
    private var waiting: [Cue] = []
    private var settled = false
    private let reduction: Int

    public init(limit: Int, decibels: Int) {
        capacity = min(3, max(1, limit))
        reduction = min(-6, decibels)
    }

    public var attenuation: Int { active.contains(where: { $0.ducks }) ? reduction : 0 }

    /// Returns the name of a lower-priority player to stop, if any.
    @discardableResult
    public mutating func enqueue(_ cue: Cue) -> String? {
        if !cue.protected {
            if active.contains(cue) || waiting.contains(cue) { return nil }
            if active.count == capacity && cue.rank == 0 { return nil }
        }
        let slot = waiting.firstIndex { $0.rank < cue.rank } ?? waiting.endIndex
        waiting.insert(cue, at: slot)
        if waiting.count > capacity && waiting.last?.protected == false { waiting.removeLast() }
        guard cue.protected, active.count == capacity, !active.contains(cue),
            let index = active.indices.min(by: { active[$0].rank < active[$1].rank }),
            !active[index].protected
        else { return nil }
        return active.remove(at: index).name
    }

    public mutating func start() -> Cue? {
        guard active.count < capacity,
            let index = waiting.firstIndex(where: { candidate in
                !active.contains { $0.name == candidate.name }
            })
        else { return nil }
        let cue = waiting.remove(at: index)
        active.append(cue)
        return cue
    }

    public mutating func finish(_ name: String) {
        active.removeAll { $0.name == name }
    }

    /// Keep active stamps audible as the room settles. Stale calls are
    /// obsolete once everyone is content.
    public mutating func settle(_ value: Bool) -> Bool {
        let rising = value && !settled
        settled = value
        if rising {
            waiting.removeAll {
                if case .rider = $0 { return true }
                return false
            }
        }
        return rising
    }

    public mutating func silence() {
        active.removeAll(keepingCapacity: true)
        waiting.removeAll(keepingCapacity: true)
    }
}
