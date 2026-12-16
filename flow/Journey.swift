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
    public init() {}
}

public enum FlowEvent: Equatable {
    case skip, elapsed, journey, settings, back, play(Int), resume
    case complete(happyTicks: Int)
    case change(Preferences)
}

/// The completed prefix is the only source of unlock state. Each stage owns
/// one best result. Replaying can improve a result without counting it twice.
public struct Journey {
    public static let campaignLength = 48
    private let stages: [StageDefinition]
    private let threshold: Int
    private var scores: [Int] = []
    public private(set) var screen: AppScreen = .opening
    public private(set) var preferences = Preferences()
    public private(set) var hasSave = false
    public var completed: Int { scores.count }
    public var current: Int { min(completed + 1, stages.count) }

    public init(stages: [StageDefinition], threshold: Int = 70) {
        // A malformed catalog must not let an ID index another stage.
        let ordered = stages.enumerated().allSatisfy { $0.element.id == $0.offset + 1 }
        self.stages = ordered && stages.count == Self.campaignLength ? stages : []
        self.threshold = min(100, max(0, threshold))
    }

    public func unlocked(_ id: Int) -> Bool {
        id > 0 && id <= current
    }

    private var ending: EndingKind {
        let happy = scores.reduce(0, +)
        let possible = stages.reduce(0) { $0 + $1.duration }
        return happy * 100 >= possible * threshold ? .lanternNight : .quietRideHome
    }

    /// An event returns false and leaves state unchanged if it cannot occur
    /// on this screen. A transition carries the ID of the *next* stage.
    @discardableResult
    public mutating func send(_ event: FlowEvent) -> Bool {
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
        let progress = Progress(scores: scores, started: hasSave, preferences: preferences)
        return try Self.bytes(Snapshot(version: 1, progress: progress, checksum: Self.checksum(progress)))
    }

    public static func load(_ data: Data?, stages: [StageDefinition], threshold: Int = 70) -> Journey {
        var result = Journey(stages: stages, threshold: threshold)
        // The same wire guard used for replay files rejects invalid UTF-8
        // keys before they reach Foundation on Linux.
        guard let data, data.count <= 64 * 1024, Replay.validBytes(Array(data)),
            let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
            snapshot.version == 1,
            (try? bytes(snapshot)) == data,
            (try? checksum(snapshot.progress)) == snapshot.checksum
        else { return result }
        let progress = snapshot.progress
        guard progress.scores.count <= result.stages.count,
            progress.started || progress.scores.isEmpty,
            zip(progress.scores, result.stages).allSatisfy({ (0...$1.duration).contains($0) })
        else { return result }
        result.preferences = progress.preferences
        result.hasSave = progress.started && !result.stages.isEmpty
        result.scores = progress.scores
        return result
    }
}
