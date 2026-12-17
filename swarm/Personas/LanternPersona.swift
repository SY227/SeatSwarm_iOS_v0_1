import Foundation
import SeatCore
import SeatFlow
import StageIO

/// An observer uses visible red wishes and legal seat previews. It never
/// reads the reference replay, future turns, stage number or lantern bars.
public struct LanternPersona {
    public struct Outcome {
        public let firstHappy: Int?
        public let moves, happy, elapsed, misses, attempts, undos: Int
    }

    private struct Board: Hashable {
        let room, seating: UInt64
        let phase, sun, noise: Int
    }
    private var picks = [Board: (Species, SeatID)]()

    public init() {}

    private mutating func choose(_ room: State) -> (Species, SeatID)? {
        let key = Board(
            room: room.stage.fingerprint, seating: room.seating.key, phase: room.phase,
            sun: room.sun ?? -1, noise: room.noisyRow ?? -1)
        if let action = picks[key] { return action }
        let note = RuleReadout(room)
        var winner: (Species, SeatID)?
        var best = note.happy
        for who in room.stage.cast {
            guard note.signs(for: who, mode: .unhappy).contains(where: { $0.status == .violated }) else {
                continue
            }
            for seat in room.graph.ids {
                let preview = RuleReadout(room, selected: who, target: seat)
                guard let next = preview.previewHappy, next > best else { continue }
                best = next
                winner = (who, seat)
            }
        }
        // Ask for the same legal improvement shown by the hint system when
        // no single exchange changes the ticket. A hidden number is not a move.
        if winner == nil, let move = Solver.path(room, depth: 3, happy: false)?.first {
            winner = (move.mover, move.to)
        }
        if let winner { picks[key] = winner }
        return winner
    }

    public mutating func play(
        _ stage: StageDefinition, seed: UInt64, novice: Bool, openingOnly: Bool = false,
        observe: (State) -> Void = { _ in }
    ) -> Outcome {
        var room = State(stage: stage, seed: seed)
        var rng = RNG(seed: seed ^ 0xB055_A57A)
        var attempts = 0
        var misses = 0
        var undos = 0
        var first: Int? = room.happy ? 0 : nil
        var firstMoves = 0
        var rules = RideRules()
        var history = RideHistory()
        var commands = [Command]()
        var settle = 0
        observe(room)
        while !room.ended {
            if room.happy && openingOnly { break }
            if room.happy && room.tick >= stage.lastWaveTick && settle >= (stage.isTutorial ? 4 : 5) * Ride.hz
            {
                break
            }
            let decision = novice ? 90 + rng.next(91) : 300 + rng.next(181)
            let goal = room.happy ? room.tick + 1 : room.tick + decision
            while !room.ended && room.tick + 1 < goal {
                room.advance()
                if room.disruption { observe(room) }
                if room.happy { break }
            }

            var inputs = [InputEvent]()
            var error = false
            if !room.ended && !room.happy && room.swaps.isEmpty,
                room.previewRisk(replacing: nil, pendingInput: false) == nil,
                let (rider, target) = choose(room)
            {
                attempts += 1
                error = rng.next(100) < (novice ? 15 : 20)
                var seat = target
                if error {
                    let choices = room.graph.ids.filter { $0 != target && $0 != room.seating.seat(of: rider) }
                    seat = choices[rng.next(choices.count)]
                    misses += 1
                }
                inputs = [.drop(rider, seat)]
                commands.append(Command(tick: room.tick + 1, event: inputs[0]))
                history.willStep(inputs, state: room, rules: rules)
            }
            let previous = room.score
            room.advance(inputs)
            if room.disruption { observe(room) }
            while !room.ended && !room.swaps.isEmpty {
                room.advance()
                if room.disruption { observe(room) }
            }
            if !room.lastCommits.isEmpty {
                history.didStep(room)
                observe(room)
                if error && !room.happy && (room.lastMoods.contains(.worse) || room.score <= previous),
                    let point = history.rewind(commands: &commands)
                {
                    (room, rules) = point
                    undos += 1
                    observe(room)
                }
            }
            if first == nil && room.happy {
                first = room.tick
                firstMoves = room.metrics.committed
                observe(room)
            }
            settle = room.happy ? settle + 1 : 0
        }
        observe(room)
        return Outcome(
            firstHappy: first, moves: firstMoves, happy: room.metrics.happyTicks, elapsed: room.tick,
            misses: misses, attempts: attempts, undos: undos)
    }
}

/// Derive and check the same per-stop percentile bands in native Swift and
/// the independent packaging script. Replays never provide a rating.
public struct LanternSurvey {
    public let csv: String
    public let rooms: Int
    public let misses, undos: Int
    public let pass: Bool

    public static func run(seeds: Int) throws -> LanternSurvey {
        guard (1...200).contains(seeds) else { throw Validation.input }
        let stages = try StageCatalog.load()
        var valid = stages.count == 48
        var csv = "stop,seed,human,novice,misses,attempts,undos\n"
        var campaigns = Array(repeating: 0, count: seeds)
        var misses = 0
        var attempts = 0
        var undos = 0
        for stage in stages {
            var player = LanternPersona()
            var humans = [LanternPersona.Outcome]()
            var novices = [LanternPersona.Outcome]()
            for index in 0..<seeds {
                let seed = UInt64(227 + index)
                let human = player.play(stage, seed: seed, novice: false, openingOnly: true)
                let novice = player.play(stage, seed: seed, novice: true, openingOnly: true)
                humans.append(human)
                novices.append(novice)
                misses += human.misses
                attempts += human.attempts
                undos += human.undos
                csv += "\(stage.id),\(seed),\(human.firstHappy ?? -1),\(novice.firstHappy ?? -1),"
                csv += "\(human.misses),\(human.attempts),\(human.undos)\n"
            }
            func percentile(_ rows: [LanternPersona.Outcome], _ pct: Int) -> Int {
                rows.map { $0.firstHappy ?? stage.duration }.sorted()[(seeds * pct - 1) / 100]
            }
            let opening = stage.venue == .bus
            let floor = 20 * Ride.hz
            // Compare both sides of a shared first-happy tick before fitting the median.
            let pivot = percentile(humans, 50)
            let before = humans.filter { ($0.firstHappy ?? stage.duration) < pivot }.count
            let through = humans.filter { ($0.firstHappy ?? stage.duration) <= pivot }.count
            let median = before + through > seeds ? pivot - 1 : pivot
            let deadline = max(median, percentile(novices, 98))
            let gold = min(stage.duration - 1, max(1, deadline))
            let silver = min(stage.duration, max(floor, gold + 1, percentile(humans, 95)))
            let bar = LanternBar(silver: silver, gold: gold)
            var silverCount = 0
            var goldCount = 0
            var noviceGold = 0
            for (index, session) in humans.enumerated() {
                let award = bar.award(firstHappy: session.firstHappy)
                if award == 3 { goldCount += 1 }
                if award >= 2 { silverCount += 1 }
                if bar.award(firstHappy: novices[index].firstHappy) == 3 { noviceGold += 1 }
                campaigns[index] += award
            }
            if silverCount * 100 < seeds * 80 || goldCount * 100 < seeds * (opening ? 40 : 25)
                || noviceGold * 100 < seeds * 95
                || stage.lanterns.bar?.gold.ticks != gold || stage.lanterns.bar?.silver.ticks != silver
            {
                valid = false
            }
            print(
                "INV-84 stop \(stage.id) silver \(silverCount), gold \(goldCount), novice gold \(noviceGold) / \(seeds). Ticks \(gold) \(silver)"
            )
        }
        let bright = campaigns.filter { $0 >= Journey.lanternGoal }.count
        print("INV-84 Lantern Night \(bright)/\(seeds). Human errors \(misses)/\(attempts), undos \(undos).")
        return LanternSurvey(
            csv: csv, rooms: stages.count, misses: misses, undos: undos, pass: valid && bright * 2 >= seeds)
    }
}
