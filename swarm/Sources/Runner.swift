import Foundation
import SeatCore

struct RunSpec {
    let name: String
    let tuning: Tuning
    let guarded: Bool
    let ticks: Int
    let probe: Bool
    var label: String { name + (guarded ? "-guard" : "-free") }
}

private enum Finding: String, Hashable {
    case invariant, stalled, noMove, noImprovement, optimal, oscillation
}

/// Projection freezes environmental events, reservations and tuning. Four bits per
/// position cover every occupant plus vacant seats, so the visited key has no
/// collisions. Search only after the three-move probe failed. Finding any higher
/// score refutes optimality even if it takes more than three exchanges to reach it.
private func placement(_ state: State) -> UInt64 {
    SeatID.all.reduce(0) { ($0 << 4) | UInt64((state.seating.occupant($1)?.rawValue ?? -1) + 1) }
}

private func optimalAmongReachable(_ initial: State) -> Bool {
    var seen: Set<UInt64> = [placement(initial)]
    var pending = [initial]
    while let room = pending.popLast() {
        for who in Species.allCases {
            guard let source = room.seating.seat(of: who) else { continue }
            for seat in SeatID.all {
                if seat.raw < source.raw && room.seating.occupant(seat) != nil { continue }
                guard let next = room.projected(who, to: seat) else { continue }
                if next.score > initial.score { return false }
                if seen.insert(placement(next)).inserted { pending.append(next) }
            }
        }
    }
    return true
}

/// Reuse the very same monitor for the live run and for shrinking a bad trace.
private struct Monitor {
    private var checkRoute = true
    private(set) var optimalCount = 0
    private var waitingSince: Int?
    private var pairs: [Int: [Int]] = [:]
    private(set) var findings: Set<Finding> = []

    mutating func inspect(_ s: State, probe: Bool) -> Finding? {
        if s.disruption { checkRoute = true }
        if s.metrics.maxLatency > Ride.maxLatencyTicks || !s.violations().isEmpty {
            if findings.insert(.invariant).inserted { return .invariant }
        }
        if s.buffered.isEmpty {
            waitingSince = nil
        } else if waitingSince == nil {
            waitingSince = s.tick
        }
        if (waitingSince.map { s.tick - $0 > Ride.maxLatencyTicks } ?? false)
            || s.swaps.contains(where: { s.tick - $0.released > Ride.maxLatencyTicks })
        {
            if findings.insert(.stalled).inserted { return .stalled }
        }
        if checkRoute && s.swaps.isEmpty && s.buffered.isEmpty {
            checkRoute = false
            if !s.happy {
                let movable = Species.allCases.contains { who in
                    (0..<10).contains { s.canMove(who, to: SeatID($0)) }
                }
                if !movable, findings.insert(.noMove).inserted { return .noMove }
                if probe, Solver.path(s, depth: 3, happy: false) == nil {
                    if optimalAmongReachable(s) {
                        optimalCount += 1
                        if findings.insert(.optimal).inserted { return .optimal }
                    } else if findings.insert(.noImprovement).inserted {
                        return .noImprovement
                    }
                }
            }
        }
        return recordCommits(s)
    }

    mutating func recordCommits(_ s: State) -> Finding? {
        // A pair means the same seats and the same two occupants (including a vacancy).
        for move in s.lastCommits {
            let a = move.from.raw
            let b = move.to.raw
            let x = move.mover.rawValue
            let y = move.displaced?.rawValue ?? 8
            let key = (10 * min(a, b) + max(a, b)) * 100 + 10 * min(x, y) + max(x, y)
            var recent = pairs[key, default: []].filter { s.tick - $0 <= 600 }
            recent.append(s.tick)
            pairs[key] = recent
            if recent.count >= 3, findings.insert(.oscillation).inserted { return .oscillation }
        }
        return nil
    }
}

private func archive(
    _ issue: Finding, _ inputs: [Command], at final: State, spec: RunSpec, seed: UInt64, persona: Persona
) throws {
    let end = final.tick
    let sameRoom = issue == .optimal || issue == .noImprovement
    let folder = URL(fileURLWithPath: "replays/seeds", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent(
        "\(persona.rawValue)-\(seed)-\(spec.label)-\(issue.rawValue).json")
    func write(_ events: [Command]) throws {
        let log = Replay(
            seed: seed, tuning: spec.tuning, commitGuard: spec.guarded,
            inputs: events, ticks: end)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(log).write(to: file, options: .atomic)
    }
    // Persist first. A failure during minimization must not lose the counterexample.
    try write(inputs)
    func reproduces(_ events: [Command]) -> Bool {
        var state = State(seed: seed, tuning: spec.tuning, commitGuard: spec.guarded)
        var monitor = Monitor()
        var i = 0
        var probePending = true
        for tick in 1...end {
            var ready: [InputEvent] = []
            while i < events.count && events[i].tick == tick {
                ready.append(events[i].event)
                i += 1
            }
            state.advance(ready)
            if sameRoom {
                if state.disruption { probePending = true }
                if probePending && state.swaps.isEmpty && state.buffered.isEmpty {
                    if tick == end && state.seating == final.seating && state.sun == final.sun
                        && state.noisyRow == final.noisyRow
                    {
                        return true
                    }
                    probePending = false
                }
            } else if issue == .oscillation {
                if !state.lastCommits.isEmpty && monitor.recordCommits(state) == issue { return true }
            } else if monitor.inspect(state, probe: spec.probe) == issue {
                return true
            }
        }
        return false
    }
    // Keep absolute ticks fixed. Coarse-to-fine deletion, capped for very long spam traces.
    var best = inputs
    if issue == .oscillation {
        let tail = inputs.filter { $0.tick >= end - 600 - Ride.maxLatencyTicks }
        if reproduces(tail) { best = tail }
    }
    var span = best.count
    var attempts = 0
    let limit = issue == .oscillation && persona != .greedy ? 10 : 64
    while span > 0 && attempts < limit {
        var i = 0
        while i < best.count && attempts < limit {
            var shorter = best
            shorter.removeSubrange(i..<min(i + span, best.count))
            if reproduces(shorter) { best = shorter } else { i += span }
            attempts += 1
        }
        span /= 2
    }
    if best.count < inputs.count { try write(best) }
}

private func threadNanos() -> UInt64 {
    var t = timespec()
    clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t)
    return UInt64(t.tv_sec) * 1_000_000_000 + UInt64(t.tv_nsec)
}

struct Session {
    let persona: Persona
    let seed: UInt64
    let metrics: Metrics
    let happyPct: Double
    let recoveryTicks: [Int]
    let successes, disruptions, censored: Int
    let violations, softlocks, unresolved, optimal, oscillations: Int
    let cpu: [UInt64]
}

func simulate(_ spec: RunSpec, seed: UInt64, persona: Persona) throws -> Session {
    var s = State(seed: seed, tuning: spec.tuning, commitGuard: spec.guarded)
    var player = Player(persona, seed: seed)
    var monitor = Monitor()
    var history: [Command] = []
    var pending: Int? = 0
    var recovery: [Int] = []
    var wins = 0
    var windows = 0
    var samples: [UInt64] = []
    samples.reserveCapacity(1 + spec.ticks / 64)
    let sampleOffset = Int((seed & 63) % UInt64(min(spec.ticks, 64)))

    for t in 1...spec.ticks {
        let inputs = player.events(s)
        for event in inputs { history.append(Command(tick: t, event: event)) }
        if (t - 1) & 63 == sampleOffset {
            let start = threadNanos()
            s.advance(inputs)
            samples.append(threadNanos() - start)
        } else {
            s.advance(inputs)
        }
        if s.disruption {
            player.disrupted(s)
            windows += 1
            pending = t
        }
        if let since = pending {
            if s.happy {
                recovery.append(t - since)
                if since != 0 { wins += 1 }
                pending = nil
            } else if t - since >= 1800 {
                pending = nil
            }
        }
        if let issue = monitor.inspect(s, probe: spec.probe) {
            try archive(issue, history, at: s, spec: spec, seed: seed, persona: persona)
        }
    }
    // The final interval can be right-censored by a shortened smoke run.
    let censored = !s.ended && (pending ?? 0) > 0 ? 1 : 0
    let problems = monitor.findings
    return Session(
        persona: persona, seed: seed, metrics: s.metrics,
        happyPct: 100 * Double(s.metrics.happyTicks) / Double(spec.ticks),
        recoveryTicks: recovery, successes: wins,
        disruptions: windows - censored, censored: censored,
        violations: problems.contains(.invariant) ? 1 : 0,
        softlocks: problems.intersection([.stalled, .noMove]).count,
        unresolved: problems.contains(.noImprovement) ? 1 : 0,
        optimal: monitor.optimalCount,
        oscillations: problems.contains(.oscillation) ? 1 : 0, cpu: samples)
}
