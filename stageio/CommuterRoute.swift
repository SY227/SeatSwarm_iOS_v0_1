#if SWIFT_PACKAGE
    import SeatCore
#endif

/// A menu choice is only a request. The proof runs off the rendering thread,
/// and the controller checks access again before accepting its result.
public enum CommuterChoice {
    case rush(Venue, seed: RushSeed, index: Int)
    case remix(Venue)

    public var venue: Venue {
        switch self {
        case .rush(let venue, _, _), .remix(let venue): return venue
        }
    }

    public static func available(_ venue: Venue, busCleared: Bool, entitlement: Entitlement) -> Bool {
        entitlement.grantsAccess || (venue == .bus && busCleared)
    }

    public func verified(in stages: [StageDefinition]) -> CommuterRoute? {
        switch self {
        case .rush(let venue, let seed, let index):
            return RushGenerator(stages: stages).verifiedWave(seed: seed, venue: venue, index: index)
                .map(CommuterRoute.rush)
        case .remix(let venue):
            return StageCatalog.verifiedRemix(venue: venue, stages: stages).map(CommuterRoute.remix)
        }
    }
}

/// No case accepts a raw stage. In particular, a Rush board can share a
/// campaign ID without being a campaign stop or a resume destination.
public enum CommuterRoute {
    case rush(RushWave)
    case remix(VerifiedRemix)

    public var stage: StageDefinition {
        switch self {
        case .rush(let wave): return wave.stage
        case .remix(let remix): return remix.stage
        }
    }

    public var seed: UInt64 {
        switch self {
        case .rush(let wave): return wave.seed.rawValue
        case .remix(let remix): return remix.replay.seed
        }
    }

    public var restart: CommuterChoice {
        switch self {
        case .rush(let wave): return .rush(wave.venue, seed: wave.seed, index: 1)
        case .remix(let remix): return .remix(remix.rule.venue)
        }
    }

    public func nextWave(after room: State) -> CommuterChoice? {
        guard case .rush(let wave) = self, room.stage.fingerprint == wave.stage.fingerprint,
            room.seed == seed,
            room.happy, wave.index < Int.max
        else { return nil }
        return .rush(wave.venue, seed: wave.seed, index: wave.index + 1)
    }
}

extension RushWave {
    public func resultLine(cleared: Bool, best: Int) -> String {
        let waves = cleared ? index : index - 1
        return "Waves cleared · \(waves)    Personal best · \(best)"
    }
}
