import SeatCore
import SeatFlow

/// Pair the same physical solutions across decision speeds. Rush has no scene
/// changes, and every release is separated from the last commit by more than
/// the seat grace window. Thinking consumes clock ticks without changing the
/// projection. The regular release path supplies the animation cost.
public struct CommuterPacing {
    public struct Route {
        fileprivate let landings: [LandingFeel]
        fileprivate let latencies: [Int]
        public let hash: UInt64
        public let grace: Int
        public var moves: Int { landings.count }
        public var chains: Int { landings.filter { !$0.chain.isEmpty }.count }

        public func cost(think: Int) -> Int {
            moves * think + latencies.reduce(0, +)
        }

        /// A ripple on the winning exchange cannot rescue a late release.
        public func clears(_ wave: RushWave, think: Int) -> Bool {
            guard think > Ride.seatGraceTicks, think <= wave.budgetTicks else { return false }
            var clock = wave.clock
            for (index, effect) in landings.enumerated() {
                let duration = think + latencies[index]
                guard duration <= clock.remainingTicks else { return false }
                for _ in 1..<duration { clock.advance() }
                if let bonus = effect.ripple { clock.grant(bonus) }
                clock.advance()
            }
            return true
        }

        /// Reissue every drop with thinking time included in the real State.
        /// A successful run must still finish before its clock runs out.
        public func replay(_ wave: RushWave, think: Int) throws -> UInt64 {
            guard think > Ride.seatGraceTicks, think <= wave.budgetTicks else { throw Validation.timing }
            let start = State(stage: wave.stage, seed: wave.seed.rawValue)
            let path = landings.map { InputEvent.drop($0.move.mover, $0.move.to) }
            let run = try CommuterPacing.play(wave, start: start, path: path, think: think)
            guard run.grace == grace, run.latencies == latencies else { throw Validation.timing }
            return run.hash
        }
    }

    public let routes: [Route]

    /// Start with the generator's proof. Try each unique physical opening that
    /// improves the room, retaining a witness per distinct (length, deadline).
    /// Reversing the two riders of one swap is never an extra decision.
    public init(_ wave: RushWave) throws {
        let start = State(stage: wave.stage, seed: wave.seed.rawValue)
        guard wave.stage.events.isEmpty, wave.stage.timeline.count == 1, !start.happy,
            (1...2).contains(wave.witness.count)
        else { throw Validation.input }
        let proof = wave.witness.map { InputEvent.drop($0.mover, $0.to) }
        var found = [try Self.play(wave, start: start, path: proof)]
        for rider in wave.stage.cast {
            guard let origin = start.seating.seat(of: rider) else { throw Validation.input }
            for seat in start.graph.ids {
                if seat.raw < origin.raw && start.seating.occupant(seat) != nil { continue }
                guard let next = start.projected(rider, to: seat) else { continue }
                guard next.happy || next.score > start.score else { continue }
                let length = next.happy ? 1 : 2
                let earnsTime = !next.happy && LandingFeel.ripple(from: start, to: next) != nil
                if found.contains(where: { $0.moves == length && ($0.grace > 0) == earnsTime }) { continue }
                guard let tail = Solver.path(next, depth: 1) else { continue }
                let path = [InputEvent.drop(rider, seat)] + tail.map { InputEvent.drop($0.mover, $0.to) }
                let route = try Self.play(wave, start: start, path: path)
                guard route.moves == length, (route.grace > 0) == earnsTime else { throw Validation.input }
                found.append(route)
            }
        }
        routes = found
    }

    private static func play(
        _ wave: RushWave, start: State, path: [InputEvent], think: Int = Ride.seatGraceTicks + 1
    ) throws -> Route {
        var room = start
        var clock = wave.clock
        var commands = [Command]()
        var hashes = [UInt64]()
        var landings = [LandingFeel]()
        var latencies = [Int]()
        var grace = 0
        for input in path {
            let release = room.tick + think
            commands.append(Command(tick: release, event: input))
            let before = room
            repeat {
                guard !room.ended, !clock.expired, room.tick < release + Ride.maxLatencyTicks else {
                    throw Validation.timing
                }
                room.advance(room.tick + 1 == release ? [input] : [])
                hashes.append(room.hash)
                if !room.lastCommits.isEmpty {
                    let effects = LandingFeel.events(from: before, to: room, chains: true)
                    guard effects.count == 1, let effect = effects.first, room.violations().isEmpty else {
                        throw Validation.input
                    }
                    landings.append(effect)
                    latencies.append(room.tick - release)
                    if let bonus = effect.ripple {
                        let prior = clock.remainingTicks
                        clock.grant(bonus)
                        if !room.happy { grace += clock.remainingTicks - prior }
                    }
                }
                clock.advance()
            } while room.lastCommits.isEmpty
        }
        let replay = Replay(
            stage: wave.stage, seed: start.seed, tuning: start.tuning, commitGuard: start.commitGuard,
            inputs: commands, ticks: room.tick)
        guard room.happy, replay.hashes(stage: wave.stage) == hashes else { throw Validation.input }
        return Route(landings: landings, latencies: latencies, hash: room.hash, grace: grace)
    }
}
