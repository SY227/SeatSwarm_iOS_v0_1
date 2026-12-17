#if SWIFT_PACKAGE
    import SeatCore
#endif

/// A recommendation can describe a gesture. It has no path to the input queue.
public struct RideHint: Equatable {
    public enum Level: Int, Equatable { case cause = 1, trail, ghost }
    public let level: Level
    public let rider: Species
    public let target: SeatID?

    /// The button advances from the stronger of an existing request and
    /// the automatic hint that the player is already seeing.
    public static func next(after request: Level?, visible: Int?) -> Level {
        let last = max(request?.rawValue ?? 0, visible ?? 0)
        if last >= Level.trail.rawValue { return .ghost }
        return last == Level.cause.rawValue ? .trail : .cause
    }

    fileprivate static func automatic(_ ticks: Int, tutorial: Bool) -> Level? {
        if ticks >= 30 * Ride.hz { return .ghost }
        if ticks >= 16 * Ride.hz || (tutorial && ticks >= 5 * Ride.hz / 2) { return .trail }
        if ticks >= 8 * Ride.hz { return .cause }
        return nil
    }

    /// A request cannot suppress the later idle trail or invent a target.
    public func showing(_ requested: Level?, idle: Int = 0, tutorial: Bool = false) -> RideHint {
        guard var shown = requested else { return self }
        if let timed = Self.automatic(idle, tutorial: tutorial), timed.rawValue > shown.rawValue {
            shown = timed
        }
        guard shown.rawValue < level.rawValue else { return self }
        return RideHint(level: shown, rider: rider, target: shown == .cause ? nil : target)
    }

    public func seats(in room: State) -> (level: Int, from: Int, to: Int)? {
        guard let from = room.seating.seat(of: rider) else { return nil }
        return (level.rawValue, from.raw, (target ?? from).raw)
    }
}

/// Observe exactly one sample per simulation tick. The camera, audio, UI
/// clock and frame rate have no part in the outcome or the replay hash.
public struct RideRules {
    public private(set) var firstHappyTick: Int?
    public private(set) var settledTicks = 0
    private var needsHelpTicks = 0
    private var priorUndos = 0
    private var searched = false
    public private(set) var searchNeeded = false
    private var suggestion: (Species, SeatID)?

    public init() {}

    public static func allContent(_ room: State) -> Bool {
        room.happy
            && room.stage.cast.allSatisfy {
                room.seating.seat(of: $0) == nil || room.satisfaction($0) >= Ride.content
            }
    }

    public static func nextWaveTick(_ room: State) -> Int? {
        guard room.stage.id != 0, !room.stage.isTutorial, room.tick < room.stage.lastWaveTick else {
            return nil
        }
        let stop = room.stage.events.first { $0.at > room.tick }?.at
        let scenery = room.stage.timeline.first { $0.at > room.tick }?.at
        return min(stop ?? room.stage.lastWaveTick, scenery ?? room.stage.lastWaveTick)
    }

    public static func canFastForward(_ room: State) -> Bool {
        !room.ended && room.swaps.isEmpty && room.buffered.isEmpty && nextWaveTick(room) != nil
            && allContent(room)
    }

    public mutating func observe(_ room: State) {
        if room.happy && firstHappyTick == nil { firstHappyTick = room.tick }
        if room.disruption || !room.lastCommits.isEmpty || priorUndos != room.metrics.undos {
            priorUndos = room.metrics.undos
            suggestion = nil
            searched = false
            searchNeeded = false
        }
        let everyone = Self.allContent(room)
        let content = room.stage.isTutorial ? everyone : room.happy
        needsHelpTicks = everyone ? 0 : needsHelpTicks + 1
        guard room.tick >= room.stage.lastWaveTick, content, room.swaps.isEmpty, room.buffered.isEmpty else {
            settledTicks = 0
            return
        }
        settledTicks += 1
    }

    public func finished(_ room: State) -> Bool {
        room.ended || (room.stage.id != 0 && settledTicks >= Ride.hz * (room.stage.isTutorial ? 4 : 5))
    }

    public static func wasSettled(_ replay: Replay, stage: StageDefinition) throws -> Bool {
        var progress = RideRules()
        let room = try replay.reconstructed(stage: stage) { progress.observe($0) }
        return progress.finished(room)
    }

    /// Idle time excludes the period before a problem appeared. A manual
    /// request can jump directly to a ghost, but disabling help always wins.
    public mutating func hint(
        _ room: State, idle: Int, enabled: Bool, requested: Bool = false, deferSearch: Bool = false
    ) -> RideHint? {
        searchNeeded = false
        guard enabled, !finished(room), room.swaps.isEmpty, room.buffered.isEmpty else { return nil }
        let ticks = min(idle, needsHelpTicks)
        guard
            let level = requested
                ? RideHint.Level.ghost : RideHint.automatic(ticks, tutorial: room.stage.isTutorial)
        else { return nil }
        guard !Self.allContent(room),
            let worried = room.stage.cast.lazy.filter({
                room.seating.seat(of: $0) != nil && room.concern($0) != nil
            }).min(by: { room.satisfaction($0) < room.satisfaction($1) })
        else { return nil }
        if level != .cause {
            if !searched {
                if deferSearch {
                    searchNeeded = true
                } else {
                    cacheHint(Self.recommendation(room))
                }
            }
            if let (rider, target) = suggestion {
                return RideHint(level: level, rider: rider, target: target)
            }
        }
        return RideHint(level: .cause, rider: worried, target: nil)
    }

    /// The host may resolve the same immutable search off the rendering thread.
    /// A nil result is cached too, until a disruption or a changed seat.
    public mutating func cacheHint(_ result: (Species, SeatID)?) {
        searchNeeded = false
        searched = true
        suggestion = result
    }

    public static func recommendation(_ room: State) -> (Species, SeatID)? {
        if room.stage.isTutorial, let owl = room.seating.seat(of: .owl),
            let result = room.projected(.duckling, to: owl), allContent(result)
        {
            return (.duckling, owl)
        }
        // Prefer an immediate solution, then a short legal improvement.
        // Cache even a failed search until a seat or preference changes.
        guard
            let move = Solver.path(room, depth: 1)?.first
                ?? Solver.path(room, depth: 3, happy: false)?.first
        else { return nil }
        if let other = move.displaced, room.satisfaction(other) < room.satisfaction(move.mover) {
            return (other, move.from)
        }
        return (move.mover, move.to)
    }
}
