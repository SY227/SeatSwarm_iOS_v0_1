#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Only drags reach this type. An ordinary tap remains an inspection.
public enum SeatRelease: Equatable {
    case land(SeatID), cancel, outside

    public init(origin: SeatID, target: SeatID?) {
        guard let target else { self = .outside; return }
        self = target == origin ? .cancel : .land(target)
    }
}

/// Each committed exchange has one diff. The Rush clock consumes the same
/// sweep that drives the paper stamp and the optional motion effect.
public struct LandingFeel {
    public let move: Move
    public let concern: Species?
    public let chain: [Species]
    private static let sweepSize = 3
    public var sweep: Bool { chain.count >= Self.sweepSize }
    public var ripple: RippleBonus? { sweep ? .calming : nil }
    public let stampMS = 0

    private static func happy(_ who: Species, in s: State) -> Bool {
        s.seating.seat(of: who) != nil
            && s.rules(who).allSatisfy {
                !$0.need || s.satisfied($0.preference, for: who)
            }
    }

    private static func chain(from before: State, to after: State) -> [Species] {
        guard after.stage.id > 4 else { return [] }
        let joined = after.stage.cast.filter {
            !happy($0, in: before) && happy($0, in: after)
        }
        return joined.count >= 2 ? joined : []
    }

    /// The pacing bots compare one candidate projection at a time. In play,
    /// only events from lastCommits can actually grant a bonus.
    public static func ripple(from before: State, to after: State) -> RippleBonus? {
        chain(from: before, to: after).count >= sweepSize ? .calming : nil
    }

    public static func events(from before: State, to after: State, chains: Bool) -> [LandingFeel] {
        guard !after.lastCommits.isEmpty else { return [] }
        var start = before
        var effects = [LandingFeel]()
        for (index, move) in after.lastCommits.enumerated() {
            // Multiple independent exchanges may land on one tick. Reapply
            // each in order so two single gains cannot form a spurious chain.
            guard let next = start.projected(move.mover, to: move.to) else { continue }
            let joined = chains ? chain(from: start, to: next) : []
            var loss: Species?
            if after.lastMoods.indices.contains(index), after.lastMoods[index] == .worse {
                loss =
                    next.stage.cast.first { happy($0, in: start) && !happy($0, in: next) }
                    ?? next.stage.cast.first { next.satisfaction($0) < start.satisfaction($0) }
                    ?? move.mover
            }
            effects.append(LandingFeel(move: move, concern: loss, chain: joined))
            start = next
        }
        return effects
    }
}

extension MasteryStamp {
    /// INV-156 verifies the full campaign's timed solver routes. Daily and
    /// Remix verify their own routes before admission. A frozen search of
    /// the final seating would omit every earlier change of scenery.
    public static func earned(
        in room: State, finished: Bool, undos: Int, earnedRipple: Bool
    ) -> Set<MasteryStamp> {
        guard finished, room.stage.id != 0, room.tick >= room.stage.lastWaveTick else { return [] }
        var result: Set<MasteryStamp> = earnedRipple ? [.ripple] : []
        guard room.happy, room.swaps.isEmpty, room.buffered.isEmpty else { return result }
        if room.stage.remix != nil && RideRules.allContent(room) { result.insert(.remix) }
        // History rewind removes its trace, whereas raw undo leaves a counter.
        let receipt = MoveReceipt(room)
        if undos == 0 && room.metrics.undos == 0 && receipt.par > 0 && receipt.moves <= receipt.par {
            result.insert(.par)
        }
        return result
    }
}

/// New signs are introduced once per play session, including when visiting
/// Daily Seat. The demonstration is a projection, never a queued drop.
public struct GlyphLesson {
    public struct Example {
        public let rider: Species
        public let wish: Preference
        public var glyph: RuleGlyph { RuleGlyph(wish) }
        public func example(in room: State) -> SeatID? {
            guard room.seating.seat(of: rider) != nil else { return nil }
            if rider == .duckling && room.stage.isTutorial, let owl = room.seating.seat(of: .owl),
                let result = room.projected(rider, to: owl), result.satisfied(wish, for: rider)
            {
                return owl
            }
            if rider == .owl && room.stage.isTutorial, let child = room.seating.seat(of: .duckling),
                let result = room.projected(rider, to: child), result.satisfied(wish, for: rider)
            {
                return child
            }
            var best = -1
            var target: SeatID?
            for slot in room.graph.ids {
                guard let result = room.projected(rider, to: slot), result.satisfied(wish, for: rider)
                else { continue }
                if result.score > best {
                    best = result.score
                    target = slot
                }
            }
            return target
        }
    }

    private var seen = Set<RuleGlyph>()
    public private(set) var pending = [Example]()
    public init() {}

    public mutating func begin(_ room: State) {
        pending.removeAll(keepingCapacity: true)
        let cast = room.stage.cast
        // Teach an unmet instance before an already-green instance.
        for met in [false, true] {
            for who in cast where room.seating.seat(of: who) != nil {
                for rule in room.rules(who) where rule.need {
                    // On the first bus both glyphs teach the same exchange.
                    if room.stage.isTutorial && rule.preference == .company && who != .owl { continue }
                    let example = Example(rider: who, wish: rule.preference)
                    if room.satisfied(rule.preference, for: who) == met, seen.insert(example.glyph).inserted {
                        pending.append(example)
                    }
                }
            }
        }
    }

    public mutating func demonstrations(idle: Int) -> [Example] {
        guard idle >= 4 * Ride.hz else { return [] }
        let ready = pending
        pending.removeAll()
        return ready
    }
}

/// Sample the chain sweep on the scene clock. Each fleck waits its turn,
/// fades in over 50 ms, then rises 54 points during a 250 ms fade.
public enum SweepMotion {
    public static let count = 12

    public static func sample(_ index: Int, elapsedUS: Int) -> (riseMilli: Int, opacityMilli: Int)? {
        let age = elapsedUS - index * 310_000 / (count - 1)
        if age < 50_000 { return (0, max(0, age) / 50) }
        guard age < 300_000 else { return nil }
        let progress = age - 50_000
        return (54 * progress / 250, 1000 - progress / 250)
    }
}
