/// Each optional puzzle reuses a finale's checked floor plan. Its stage ID,
/// clock, opening seats and replay fingerprint are independent of the finale.
public enum VenueRemix: String, CaseIterable, Sendable {
    case bus = "Express Stop"
    case cafe = "Rush Counter"
    case theater = "Late Curtain"
    case wedding = "Toast Table"
    case ferry = "Crosswind Deck"
    case concert = "Encore Swell"

    public init(_ venue: Venue) {
        switch venue {
        case .bus: self = .bus
        case .cafe: self = .cafe
        case .theater: self = .theater
        case .wedding: self = .wedding
        case .ferry: self = .ferry
        case .concert: self = .concert
        }
    }

    public var title: String { rawValue }
    public var venue: Venue { source.venue }

    fileprivate var source: (venue: Venue, stop: Int) {
        switch self {
        case .bus: return (.bus, 8)
        case .cafe: return (.cafe, 16)
        case .theater: return (.theater, 24)
        case .wedding: return (.wedding, 32)
        case .ferry: return (.ferry, 40)
        case .concert: return (.concert, 48)
        }
    }

    public var instruction: String {
        switch self {
        case .bus: return "Dog and Skunk trade seats halfway through."
        case .cafe: return "Two tables exchange pairs at the rush."
        case .theater: return "Keep Owl away from the noisy row as lights dim."
        case .wedding: return "Seat both ducks together at the toast table."
        case .ferry: return "Follow the breeze to the opposite rail."
        case .concert: return "Follow both beats as the loud row shifts."
        }
    }
}

extension StageDefinition {
    fileprivate init?(remixing base: StageDefinition, rule: VenueRemix, par: Int) {
        guard base.id == rule.source.stop, base.venue == rule.venue, base.remix == nil,
            base.lesson == .finale, base.timeline.count > 1, base.graph.layout != nil,
            base.cast == Species.allCases
        else { return nil }
        let beat = Ride.perCharTicks
        let opening: [Species?]
        var wishes = base.profiles
        var extras = base.today
        switch rule {
        case .bus:
            opening = [.duckling, nil, .bunny, nil, .parentDuck, .cat, .parrot, .dog, .owl, nil, nil, .skunk]
            // The two fares have opposite wishes so their exchange matters
            // even when the player plans a different opening solution.
            wishes[Species.skunk.rawValue] = [Rule(.alone, true)]
            extras[Species.skunk.rawValue] = []
            timeline = [
                Segment(at: 0, scenery: .nature, side: .both, light: 88),
                Segment(at: beat, scenery: .street, side: .both, light: 74, cue: .horn),
            ]
            events = [Stop(at: beat, change: .expressStop, cue: .horn)]
        case .cafe:
            opening = [.cat, nil, .owl, nil, .duckling, nil, .bunny, nil, .parrot, .parentDuck, .skunk, .dog]
            guard base.graph.count == opening.count, base.graph[SeatID(0)].across == 4,
                base.graph[SeatID(2)].across == 6
            else { return nil }
            timeline = [
                Segment(at: 0, scenery: .street, side: .both, light: 82),
                Segment(at: beat, scenery: .street, side: .both, light: 98, cue: .bakery),
            ]
            events = [Stop(at: beat, change: .rushCounter, cue: .bakery)]
        case .theater:
            opening = [.owl, .cat, nil, .parentDuck, .duckling, .bunny, .skunk, .dog, .parrot, nil]
            timeline = [
                Segment(at: 0, scenery: .screen, side: .both, light: 82),
                Segment(at: beat, scenery: .screen, side: .both, light: 28, cue: .band),
            ]
            events = [Stop(at: beat, change: .frontNoise, cue: .band)]
        case .wedding:
            opening = [.parrot, nil, .skunk, .dog, .parentDuck, .duckling, .owl, .bunny, .cat, nil]
            // Only the two seats at the head table face the final toast.
            // Both remain ordinary drop targets, even after the pair arrives.
            let head = base.graph.ids.filter { base.graph[$0].side == .left }
            guard head == [SeatID(0), SeatID(1)] else { return nil }
            wishes[Species.cat.rawValue] = [Rule(.window, true)]
            extras[Species.cat.rawValue] = []
            wishes[Species.dog.rawValue] = [Rule(.company, true)]
            for duck in [Species.duckling, .parentDuck] {
                let partner: Species = duck == .duckling ? .parentDuck : .duckling
                extras[duck.rawValue] = [Rule(.openView, true)]
                wishes[duck.rawValue] = [Rule(.near(partner), true)] + extras[duck.rawValue]
            }
            timeline = [
                Segment(at: 0, scenery: .landmark, side: .right, light: 80),
                Segment(at: beat, scenery: .nature, side: .left, light: 98, cue: .flowers),
            ]
            events = []
        case .ferry:
            opening = [.cat, .dog, nil, .duckling, .parentDuck, .skunk, .parrot, nil, nil, .bunny, .owl, nil]
            extras[Species.dog.rawValue] = [Rule(.openView, true)]
            wishes[Species.dog.rawValue] += extras[Species.dog.rawValue]
            timeline = [
                Segment(at: 0, scenery: .water, side: .left, light: 92),
                Segment(at: beat, scenery: .water, side: .right, light: 66, cue: .horn),
            ]
            events = []
        case .concert:
            opening = [.owl, .bunny, nil, .parrot, .duckling, .dog, nil, nil, .parentDuck, .skunk, nil, .cat]
            timeline = [
                Segment(at: 0, scenery: .stage, side: .left, light: 55),
                Segment(at: beat, scenery: .stage, side: .right, light: 90, cue: .band),
                Segment(at: beat * 2, scenery: .stage, side: .left, light: 70, cue: .band),
            ]
            events = [
                Stop(at: beat, change: .frontNoise, cue: .band),
                Stop(at: beat * 2, change: .rearNoise, cue: .band),
            ]
        }
        let riders = opening.compactMap { $0 }
        guard opening.count == base.graph.count, riders.count == base.cast.count,
            Set(riders) == Set(base.cast), wishes.allSatisfy({ (1...3).contains($0.count) })
        else { return nil }

        id = 900 + base.id / 8
        remix = rule
        venue = base.venue
        title = rule.title
        storyBeat = rule.instruction
        duration = rule == .bus ? 2 * beat : 120 * Ride.hz
        target = 100
        graph = base.graph
        initial = opening
        cast = base.cast
        profiles = wishes
        today = extras
        roles = nil
        twists = base.twists
        lesson = .challenge
        isTutorial = false
        let baseTargets = LanternTargets.standard
        lanterns = LanternTargets(
            silver: baseTargets.silver, gold: baseTargets.gold, moves: par, bar: nil, source: nil)
        // Bump the revision for changes to wishes or system exchanges.
        var key = base.fingerprint ^ 0x52454D4958000001
        func mix(_ value: Int) { key = (key ^ UInt64(value)) &* 1099511628211 }
        mix(duration)
        for seat in opening { mix((seat?.rawValue ?? -1) + 1) }
        for scene in timeline {
            mix(scene.at)
            mix(scene.light)
            for byte in (scene.side.rawValue + scene.scenery.rawValue + scene.cue.rawValue).utf8 {
                mix(Int(byte))
            }
        }
        for stop in events {
            mix(stop.at)
            mix(stop.change.rawValue)
        }
        fingerprint = key
    }
}

extension State {
    /// The normal stop boundary has already settled any pending releases.
    /// Exchange occupied or empty places without charging a player move,
    /// adding an Undo entry or awarding a chain.
    mutating func applyRemix(_ change: Change) {
        func exchange(_ a: SeatID, _ b: SeatID) {
            if let who = seating.occupant(a), let next = projected(who, to: b) {
                seating = next.seating
            } else if let who = seating.occupant(b), let next = projected(who, to: a) {
                seating = next.seating
            }
        }
        if stage.remix == .bus, change == .expressStop,
            let dog = seating.seat(of: .dog), let skunk = seating.seat(of: .skunk)
        {
            exchange(dog, skunk)
        } else if stage.remix == .cafe, change == .rushCounter {
            exchange(SeatID(0), SeatID(2))
            exchange(SeatID(4), SeatID(6))
        }
    }
}

/// A frozen-board answer is insufficient for a timed puzzle. Require a new
/// solution at each disruption and replay the entire trace before publication.
public struct VerifiedRemix {
    public let stage: StageDefinition
    public let rule: VenueRemix
    public let replay: Replay
    public var commands: [Command] { replay.inputs }

    private init(stage: StageDefinition, rule: VenueRemix, replay: Replay) {
        self.stage = stage
        self.rule = rule
        self.replay = replay
    }

    public static func verified(venue: Venue, stages: [StageDefinition]) -> VerifiedRemix? {
        let rule = VenueRemix(venue)
        let matches = stages.filter { $0.id == rule.source.stop }
        guard matches.count == 1, let draft = StageDefinition(remixing: matches[0], rule: rule, par: 0) else {
            return nil
        }
        var room = State(stage: draft, commitGuard: false)
        var inputs = [Command]()
        let boundaries = Set(draft.timeline.map(\.at) + draft.events.map(\.at)).sorted()
        for boundary in boundaries {
            while room.tick < boundary { room.advance() }
            guard room.tick == boundary, let moves = Solver.path(room, depth: 2), !moves.isEmpty else {
                return nil
            }
            for move in moves {
                let input = InputEvent.drop(move.mover, move.to)
                inputs.append(Command(tick: room.tick + 1, event: input))
                room.advance([input])
                for _ in 0..<room.tuning.animTicks { room.advance() }
                guard room.lastCommits == [move] else { return nil }
                for _ in 0..<room.tuning.seatGraceTicks { room.advance() }
            }
            guard room.happy, room.violations().isEmpty else { return nil }
        }
        for _ in 0..<(5 * Ride.hz) { room.advance() }
        // Publish only the timed solver's exact number of player exchanges.
        // Replay that final ticket as a check against proof or board drift.
        guard let stage = StageDefinition(remixing: matches[0], rule: rule, par: inputs.count) else {
            return nil
        }
        let replay = Replay(
            stage: stage, seed: room.seed, tuning: room.tuning, commitGuard: room.commitGuard, inputs: inputs,
            ticks: room.tick)
        guard let check = try? replay.reconstructed(stage: stage, observe: { _ in }),
            check.hash == room.hash, check.happy, !check.ended, check.metrics.committed == inputs.count,
            check.metrics.committed == stage.lanterns.moves,
            check.swaps.isEmpty, check.buffered.isEmpty
        else { return nil }
        return VerifiedRemix(stage: stage, rule: rule, replay: replay)
    }
}
