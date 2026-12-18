/// The same ticket, venue and one-based wave number always describe the same deal.
public struct RushSeed: Equatable, Sendable {
    public let rawValue: UInt64
    public init(_ rawValue: UInt64) { self.rawValue = rawValue }
}

/// Advance once after processing the landings for a simulation tick. A last-tick
/// sweep can save a wave. Undo cannot refund time or farm the same extension.
public struct RushClock: Equatable, Sendable {
    public let initialTicks: Int
    public private(set) var remainingTicks: Int
    public private(set) var granted = false
    public var expired: Bool { remainingTicks == 0 }

    fileprivate init(ticks: Int) {
        initialTicks = ticks
        remainingTicks = ticks
    }

    public mutating func advance() {
        if !expired { remainingTicks -= 1 }
    }

    public mutating func grant(_ bonus: RippleBonus) {
        guard !expired, !granted else { return }
        remainingTicks += bonus.graceTicks
        granted = true
    }
}

public typealias RushGenerator = RushWave.Generator

/// Only the nested generator can construct this value. A proof always belongs
/// to the exact immutable board the player will see, including its exterior.
public struct RushWave {
    public let seed: RushSeed
    public let index: Int
    public let stage: StageDefinition
    public let witness: [Move]
    public let budgetTicks: Int
    public var moveBound: Int { witness.count }
    public var venue: Venue { stage.venue }
    public var clock: RushClock { RushClock(ticks: budgetTicks) }

    private init(seed: RushSeed, index: Int, stage: StageDefinition, witness: [Move], budgetTicks: Int) {
        self.seed = seed
        self.index = index
        self.stage = stage
        self.witness = witness
        self.budgetTicks = budgetTicks
    }

    public struct Generator {
        private let stages: [StageDefinition]

        public init(stages: [StageDefinition]) {
            self.stages = stages.filter { $0.remix == nil && !$0.isTutorial }.sorted { $0.id < $1.id }
        }

        public func verifiedWave(seed: RushSeed, venue: Venue, index: Int) -> RushWave? {
            guard index > 0 else { return nil }
            let pool = stages.filter {
                guard $0.venue == venue else { return false }
                switch $0.lesson {
                case .teach, .twist: return false
                case .combine: return true
                case .challenge: return index >= 4
                case .finale: return index >= 8
                }
            }
            let seconds = max(Ride.rushFloorSeconds, Ride.rushOpeningSeconds - (index - 1))
            let ticks = seconds * Ride.hz
            let bound = index < 4 ? 1 : 2
            var rng = RNG(seed: seed.rawValue ^ (UInt64(index) &* 0x9e3779b97f4a7c15))
            let start = rng.next(pool.count)
            for offset in pool.indices {
                let template = pool[(start + offset) % pool.count]
                guard let board = Self.deal(template, bound: bound, rng: &rng) else { continue }
                let stage = StageDefinition(rush: board, ticks: ticks)
                let room = State(stage: stage, seed: seed.rawValue)
                guard let path = Solver.path(room, depth: bound), !path.isEmpty, path.count <= bound,
                    Self.reachesGoal(room, path: path, ticks: ticks)
                else { continue }
                return RushWave(seed: seed, index: index, stage: stage, witness: path, budgetTicks: ticks)
            }
            return nil
        }

        /// Each pair of occupied seats is one decision. An empty seat can
        /// only be the destination, even when it has the lower index.
        private static func exchanges(_ room: State) -> [State] {
            var results = [State]()
            for rider in room.stage.cast {
                guard let from = room.seating.seat(of: rider) else { continue }
                for to in room.graph.ids {
                    if to.raw < from.raw && room.seating.occupant(to) != nil { continue }
                    if let next = room.projected(rider, to: to) { results.append(next) }
                }
            }
            return results
        }

        /// Start from the venue's own rules and graph. A bounded greedy walk
        /// finds a comfortable arrangement. Ties use the canonical seating key.
        /// A local optimum skips this template without relaxing any preference.
        private static func deal(_ template: StageDefinition, bound: Int, rng: inout RNG) -> State? {
            var room = State(stage: template)
            let full = template.cast.count * State.fullScore
            for _ in template.cast where room.score < full {
                var best = room
                for next in exchanges(room) {
                    if next.score > best.score
                        || (next.score == best.score && next.seating.key < best.seating.key)
                    {
                        best = next
                    }
                }
                room = best
            }
            guard room.score == full else { return nil }

            // Vary the solution itself, then disturb it by reversible moves.
            // On longer waves leave opportunities to plan a sweep first.
            for _ in template.cast {
                let rider = template.cast[rng.next(template.cast.count)]
                let seat = room.graph.ids[rng.next(room.graph.count)]
                if let next = room.projected(rider, to: seat), next.score == full { room = next }
            }
            for step in 0..<bound {
                var options = exchanges(room).filter { $0.score < room.score }
                if options.isEmpty { break }
                if step > 0 && rng.next(2) == 0 {
                    let content = template.cast.filter { room.satisfaction($0) >= Ride.content }
                    let sweeps = options.filter { next in
                        content.filter { next.satisfaction($0) < Ride.content }.count >= 3
                    }
                    if !sweeps.isEmpty { options = sweeps }
                }
                room = options[rng.next(options.count)]
            }
            return room.score < full ? room : nil
        }

        /// The search uses projections. Replay real drops through the input
        /// buffer as well, leaving every seat grace window to expire first.
        private static func reachesGoal(_ start: State, path: [Move], ticks: Int) -> Bool {
            var room = start
            for move in path {
                for _ in 0..<Ride.seatGraceTicks { room.advance() }
                room.advance([.drop(move.mover, move.to)])
                for _ in 0..<room.tuning.animTicks { room.advance() }
                guard room.tick <= ticks, room.lastCommits == [move], room.violations().isEmpty else {
                    return false
                }
            }
            return room.happy
        }
    }
}

extension StageDefinition {
    /// A Rush wave is one frozen scene. Its simulation lasts long enough for
    /// the optional sweep. RushClock owns the earlier unextended deadline.
    fileprivate init(rush board: State, ticks: Int) {
        let source = board.stage
        id = source.id
        venue = source.venue
        title = source.title
        storyBeat = source.storyBeat
        graph = source.graph
        cast = source.cast
        profiles = source.profiles
        today = source.today
        roles = source.roles
        twists = source.twists
        lesson = source.lesson
        isTutorial = false
        remix = nil
        lanterns = .standard
        target = 100
        initial = source.graph.ids.map { board.seating.occupant($0) }
        events = []
        timeline = [board.exterior]
        duration = ticks + RippleBonus.calming.graceTicks
        let key = (source.fingerprint ^ board.seating.key) &* 1099511628211
        fingerprint = (key ^ UInt64(duration)) &* 1099511628211
    }
}
