import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

public enum EndingKind: String, Codable, Equatable {
    case lanternNight, quietRideHome
}

public enum AppScreen: Equatable {
    case opening, menu, map, settings
    case stage(Int), transition(Int), ending(EndingKind)
}

public struct Preferences: Codable, Equatable {
    public var sound = true
    public var music = true
    public var haptics = true
    public var reduced = false
    // Nil keeps existing v1 save checksums valid, including the original four settings.
    private var hintChoice: Bool?
    private var relaxChoice: Bool?
    private var signChoice: SignMode?
    public var signs: SignMode {
        get { signChoice ?? .always }
        set { signChoice = newValue == .always ? nil : newValue }
    }
    public var hints: Bool {
        get { hintChoice ?? true }
        set { hintChoice = newValue ? nil : false }
    }
    public var relax: Bool {
        get { relaxChoice ?? false }
        set { relaxChoice = newValue ? true : nil }
    }
    public init() {}
}

public enum FlowEvent: Equatable {
    case skip, elapsed, journey, settings, back, play(Int), resume
    case complete(happyTicks: Int)
    case begin, showMap, watchEnding
    case finish(happyTicks: Int, elapsed: Int, swaps: Int)
    case change(Preferences)
}

/// Modern journeys key each best result by stable stage ID. An unavailable
/// stage cannot transfer its score to a neighbour, even on a later repair.
/// The v0.2 replay harness retains its strict 48-stage, weighted-tick rules.
public struct Journey {
    public static let campaignLength = 48
    private let stages: [StageDefinition]
    private let threshold: Int
    private var scores: [Int] = []
    public private(set) var screen: AppScreen = .opening
    public private(set) var preferences = Preferences()
    public private(set) var hasSave = false
    public static let lanternGoal = 100
    private var awards: [Int: Int]?
    public private(set) var lastAward = 0
    public var totalLanterns: Int { awards?.values.reduce(0, +) ?? completed }
    public var completed: Int {
        guard let awards else { return scores.count }
        return stages.filter { awards[$0.id] != nil }.count
    }
    public var current: Int {
        guard let awards else { return min(completed + 1, stages.count) }
        return stages.first { awards[$0.id] == nil }?.id ?? stages.last?.id ?? 0
    }

    public func lanterns(for id: Int) -> Int {
        if let awards { return awards[id] ?? 0 }
        return id > 0 && id <= completed ? 1 : 0
    }

    public init(validatedStages stages: [StageDefinition]) {
        let ordered = zip(stages, stages.dropFirst()).allSatisfy { $0.id < $1.id }
        self.stages = ordered && (stages.first?.id ?? 0) > 0 ? stages : []
        threshold = 70
        awards = [:]
    }

    #if SWIFT_PACKAGE
        public init(stages: [StageDefinition], threshold: Int = 70) {
            // A malformed catalog must not let an ID index another stage.
            let ordered = stages.enumerated().allSatisfy { $0.element.id == $0.offset + 1 }
            self.stages = ordered && stages.count == Self.campaignLength ? stages : []
            self.threshold = min(100, max(0, threshold))
        }
    #endif
    public func unlocked(_ id: Int) -> Bool {
        if let awards {
            return (id == current || awards[id] != nil) && stages.contains { $0.id == id }
        }
        return id > 0 && id <= current
    }

    /// A retained checkpoint may refer to a stop no longer offered by this catalog.
    public func resumeStop(paused: Int?) -> Int? {
        guard hasSave else { return nil }
        if let paused, unlocked(paused) { return paused }
        return current
    }

    public mutating func resetProgress() {
        scores.removeAll()
        awards?.removeAll()
        hasSave = false
        lastAward = 0
        firstHappyTick = nil
        screen = .menu
    }

    private var firstHappyTick: Int?

    /// A transient observation belongs to one stop, including on replay.
    /// Never put the current result or an in-progress clock in a journey save.
    public mutating func recordFirstHappy(_ tick: Int?) {
        guard case .stage = screen else { return }
        firstHappyTick = tick
    }

    private mutating func finish(_ id: Int, happy: Int, elapsed: Int, swaps: Int) -> Bool {
        guard let stage = stages.first(where: { $0.id == id }),
            elapsed > 0, elapsed <= stage.duration, (0...elapsed).contains(happy), swaps >= 0
        else { return false }
        if let first = firstHappyTick {
            guard (0...elapsed).contains(first), happy > 0 || first == elapsed else { return false }
        }
        let best = lanterns(for: id)
        let target = stage.lanterns
        // A first-solve observation is authoritative. Build 5 result logs
        // contain only the older elapsed, happy and move totals.
        if let first = firstHappyTick, let bar = target.bar {
            lastAward = bar.award(firstHappy: first)
        } else if happy * 100 >= elapsed * target.gold && swaps <= target.moves + 2 {
            lastAward = 3
        } else {
            lastAward = happy * 100 >= elapsed * target.silver ? 2 : 1
        }
        firstHappyTick = nil
        awards?[id] = max(best, lastAward)
        if best > 0 {
            screen = .map
        } else if completed == stages.count {
            screen = .ending(earnedEnding)
        } else if let next = stages.first(where: { $0.id == current }) {
            screen = next.venue == stage.venue ? .stage(next.id) : .transition(next.id)
        }
        return true
    }

    private var earnedEnding: EndingKind {
        totalLanterns >= Self.lanternGoal ? .lanternNight : .quietRideHome
    }

    #if SWIFT_PACKAGE
        private var ending: EndingKind {
            let happy = scores.reduce(0, +)
            let possible = stages.reduce(0) { $0 + $1.duration }
            return happy * 100 >= possible * threshold ? .lanternNight : .quietRideHome
        }
    #endif
    /// An event returns false and leaves state unchanged if it cannot occur
    /// on this screen. A transition carries the ID of the *next* stage.
    @discardableResult
    public mutating func send(_ event: FlowEvent) -> Bool {
        if awards != nil {
            switch (screen, event) {
            case (.opening, .back), (.menu, .back):
                screen = .menu
                return true
            case (.transition, .back):
                screen = .map
                return true
            case (.opening, .skip), (.opening, .elapsed):
                if !hasSave && unlocked(current) {
                    screen = .stage(current)
                    hasSave = true
                    return true
                }
            case (.map, .watchEnding):
                guard !stages.isEmpty, completed == stages.count else { return false }
                screen = .ending(earnedEnding)
                return true
            case (.menu, .begin):
                guard unlocked(current) else { return false }
                screen = .stage(current)
                hasSave = true
                return true
            case (.menu, .play(let id)):
                guard unlocked(id) else { return false }
                screen = .stage(id)
                hasSave = true
                return true
            // Debug launches present a room before the story has started.
            case (.opening, .change(let options)), (.stage, .change(let options)):
                preferences = options
                return true
            case (.stage, .back):
                firstHappyTick = nil
                screen = .map
                return true
            case (.stage, .showMap), (.transition, .showMap), (.ending, .showMap), (.map, .showMap):
                firstHappyTick = nil
                screen = .map
                return true
            case (.stage(let id), .finish(let happy, let elapsed, let swaps)):
                return finish(id, happy: happy, elapsed: elapsed, swaps: swaps)
            case (.stage, .complete): return false
            default: break
            }
        }
        switch (screen, event) {
        case (.opening, .skip), (.opening, .elapsed): screen = .menu
        case (.menu, .journey): screen = .map
        case (.menu, .settings): screen = .settings
        case (.menu, .resume):
            guard hasSave, unlocked(current) else { return false }
            screen = .stage(current)
        case (.settings, .change(let options)): preferences = options
        case (.map, .back), (.settings, .back), (.ending, .back),
            (.ending, .skip), (.ending, .elapsed):
            screen = .menu
        case (.map, .play(let id)):
            guard unlocked(id) else { return false }
            screen = .stage(id)
            hasSave = true
        case (.stage, .back): screen = .map
        case (.transition(let id), .skip), (.transition(let id), .elapsed):
            screen = .stage(id)
        case (.stage(let id), .complete(let happyTicks)):
            #if SWIFT_PACKAGE
                let stage = stages[id - 1]
                guard (0...stage.duration).contains(happyTicks) else { return false }
                if id == completed + 1 {
                    scores.append(happyTicks)
                } else {
                    scores[id - 1] = max(scores[id - 1], happyTicks)
                }
                if id == stages.count {
                    screen = .ending(ending)
                } else if stages[id].venue != stage.venue {
                    screen = .transition(id + 1)
                } else {
                    screen = .stage(id + 1)
                }
            #else
                return false
            #endif
        default: return false
        }
        return true
    }
}

// Store progress independently of the current screen. Restoring starts at
// the opening so the app can either play it or skip straight to the menu.
extension Journey {
    private struct Progress: Codable {
        let scores: [Int]
        let started: Bool
        let preferences: Preferences
        let awards: [Int: Int]?
    }

    private struct Snapshot: Codable {
        let version: Int
        let progress: Progress
        let checksum: String
    }

    private static func bytes<T: Encodable>(_ object: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(object)
    }

    // Detect accidental corruption. This checksum is not an authentication key.
    private static func checksum(_ progress: Progress) throws -> String {
        let value = try bytes(progress).reduce(UInt64(14695981039346656037)) { hash, byte in
            (hash ^ UInt64(byte)) &* 1099511628211
        }
        return String(value, radix: 16)
    }

    public func encoded() throws -> Data {
        let progress = Progress(
            scores: scores, started: hasSave, preferences: preferences, awards: awards)
        return try Self.bytes(Snapshot(version: 1, progress: progress, checksum: Self.checksum(progress)))
    }

    private static func decode(_ data: Data?) -> Progress? {
        // The same wire guard used for replay files rejects invalid UTF-8
        // keys before they reach Foundation on Linux.
        guard let data, data.count <= 64 * 1024, Replay.validBytes(Array(data)),
            let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
            snapshot.version == 1,
            (try? bytes(snapshot)) == data,
            (try? checksum(snapshot.progress)) == snapshot.checksum
        else { return nil }
        return snapshot.progress
    }

    public static func load(_ data: Data?, validatedStages stages: [StageDefinition]) -> Journey {
        var result = Journey(validatedStages: stages)
        guard let progress = decode(data) else { return result }
        if let awards = progress.awards {
            guard progress.scores.isEmpty, progress.started || awards.isEmpty,
                awards.allSatisfy({ (1...4096).contains($0.key) && (1...3).contains($0.value) })
            else { return result }
            result.awards = awards
        } else {
            // A v0.2 result proves completion but did not record a swap count.
            guard progress.scores.count <= campaignLength, progress.started || progress.scores.isEmpty,
                progress.scores.allSatisfy({ (0...Ride.duration).contains($0) })
            else { return result }
            for index in progress.scores.indices { result.awards?[index + 1] = 1 }
        }
        let savedPreferences = progress.preferences
        result.preferences = savedPreferences
        result.hasSave = progress.started
        return result
    }

    #if SWIFT_PACKAGE
        public static func load(_ data: Data?, stages: [StageDefinition], threshold: Int = 70) -> Journey {
            var result = Journey(stages: stages, threshold: threshold)
            guard let progress = decode(data), progress.awards == nil,
                progress.scores.count <= result.stages.count,
                progress.started || progress.scores.isEmpty,
                zip(progress.scores, result.stages).allSatisfy({ (0...$1.duration).contains($0) })
            else { return result }
            result.preferences = progress.preferences
            result.hasSave = progress.started && !result.stages.isEmpty
            result.scores = progress.scores
            return result
        }
    #endif

}
