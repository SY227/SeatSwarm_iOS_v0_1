import SeatCore

enum Persona: String, CaseIterable {
    case random, greedy
    case minimum = "min-swap"
    case idle, griefer
}

/// Plans use public game actions. No bot can install a seating or skip a simulation tick.
struct Player {
    let persona: Persona
    private let riders: [Species]
    private var rng: RNG
    private var nextAction: Int
    private var burst: [Command] = []
    private var plan: [Move] = []

    init(_ persona: Persona, seed: UInt64, cast: [Species]) {
        self.riders = cast
        self.persona = persona
        rng = RNG(seed: seed ^ 0xB055_A57A)
        nextAction = persona == .griefer ? 1 : 90 + rng.next(91)
    }

    mutating func disrupted(_ state: State) {
        guard persona == .minimum || persona == .greedy else { return }
        plan.removeAll(keepingCapacity: true)
        nextAction = state.tick + 60 + rng.next(121)
    }

    mutating func events(_ s: State, plans: Plans) -> [InputEvent] {
        let t = s.tick + 1
        guard persona != .idle, t >= nextAction else { return [] }
        if persona == .griefer { return attack(s, tick: t) }

        guard s.swaps.isEmpty, s.buffered.isEmpty else { return [] }
        if persona == .random {
            nextAction = t + 300 + rng.next(601)
            if let event = randomLegal(s) { return [event] }
            return []
        }

        // Reconsider after the next change, not every frame of a settled room.
        nextAction = Int.max
        if persona == .minimum, s.happy { return [] }
        if persona == .minimum {
            if plan.isEmpty {
                plan = s.stage.id == 0 ? (Solver.path(s) ?? []) : plans.route(s)
            }
            if let first = plan.first, s.canMove(first.mover, to: first.to) {
                plan.removeFirst()
                nextAction = t + 150 + rng.next(121)
                return [.drop(first.mover, first.to)]
            }
            plan.removeAll(keepingCapacity: true)
        }

        let choices = plans.best(s) { bestImprovements(s) }
        if !choices.isEmpty {
            let index = rng.next(choices.count)
            nextAction = t + 150 + rng.next(121)
            return [choices[index]]
        }
        return []
    }

    /// Rejection sampling is uniform over legal directed drags. A bounded fallback
    /// handles positions with very few legal moves without stalling the runner.
    private mutating func randomLegal(_ s: State) -> InputEvent? {
        for _ in 0..<32 {
            let c = riders[rng.next(riders.count)]
            let target = s.graph.ids[rng.next(s.graph.count)]
            if s.canMove(c, to: target) { return .drop(c, target) }
        }
        var legal: [InputEvent] = []
        for c in riders {
            for seat in s.graph.ids where s.canMove(c, to: seat) {
                legal.append(.drop(c, seat))
            }
        }
        return legal.isEmpty ? nil : legal[rng.next(legal.count)]
    }

    private func bestImprovements(_ s: State) -> [InputEvent] {
        var high = s.score
        var choices: [InputEvent] = []
        for who in riders {
            guard let source = s.seating.seat(of: who) else { continue }
            for target in s.graph.ids {
                // Both directions of an occupied swap have the same score.
                if target.raw < source.raw && s.seating.occupant(target) != nil { continue }
                guard let p = s.projected(who, to: target), p.score > s.score else { continue }
                if p.score > high {
                    high = p.score
                    choices.removeAll(keepingCapacity: true)
                }
                if p.score == high { choices.append(.drop(who, target)) }
            }
        }
        return choices
    }

    /// Aim at the exact coyote edges and their immediate neighbors. Each burst
    /// also tries a conflicting drop during the animation, then a pair of undos.
    private mutating func attack(_ s: State, tick t: Int) -> [InputEvent] {
        if burst.isEmpty {
            let index = rng.next(riders.count)
            let who = riders[index]
            let peer = riders[(index + 1 + rng.next(riders.count - 1)) % riders.count]
            let target = s.graph.ids[rng.next(s.graph.count)]
            let other = s.graph.ids[(target.raw + 1 + rng.next(s.graph.count - 1)) % s.graph.count]
            let mode = rng.next(6)
            let w = mode == 0 ? s.tuning.cancelTicks : s.tuning.confirmTicks
            let edge = w + rng.next(3) - 1
            let intent: InputEvent =
                mode == 0 ? .cancel(who) : (mode == 1 ? .retarget(who, other) : .confirm(who))
            burst = [
                Command(tick: t, event: .drop(who, target)),
                Command(tick: t + edge, event: intent),
                Command(tick: t + s.tuning.animTicks - 2, event: .drop(peer, target)),
                Command(tick: t + s.tuning.animTicks, event: .drop(who, other)),
                Command(tick: t + 40, event: .outside),
            ]
            if mode == 3 {
                burst.append(Command(tick: t + 1, event: .drop(who, other)))
            }
            if mode == 4 {
                let locked = s.graph.ids.first { s.seating.locked($0) }
                let invalid = locked ?? s.seating.seat(of: peer) ?? target
                burst.append(Command(tick: t + 2, event: .drop(peer, invalid)))
            }
            if mode == 5 {
                burst.append(Command(tick: t + 60, event: .undo))
                burst.append(Command(tick: t + 61, event: .undo))
            }
            burst.sort { $0.tick > $1.tick }
        }
        var now: [InputEvent] = []
        while let action = burst.last, action.tick == t {
            now.append(action.event)
            burst.removeLast()
        }
        nextAction = burst.last?.tick ?? t + 25 + rng.next(91)
        return now
    }
}
