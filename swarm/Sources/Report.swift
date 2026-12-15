import Foundation
import SeatCore

private func median(_ raw: [Double]) -> Double {
    if raw.isEmpty { return 0 }
    let a = raw.sorted()
    return (a[a.count / 2] + a[(a.count - 1) / 2]) / 2
}

private func cpu(_ sorted: [UInt64], _ percentile: Int) -> Double {
    guard !sorted.isEmpty else { return 0 }
    let rank = (percentile * sorted.count + 99) / 100
    return Double(sorted[rank - 1]) / 1000
}

private func number(_ value: Double) -> String { String(format: "%.2f", value) }
private func ratio(_ n: Int, _ d: Int) -> Double { d == 0 ? 0 : 100 * Double(n) / Double(d) }
private func percent(_ n: Int, _ d: Int) -> String { d == 0 ? "—" : "\(number(ratio(n,d)))%" }

struct Report {
    var lines: [String] = []
    var csv: [String] = []
    var failure = false
    var missed = false

    init(first: UInt64, count: Int, ticks: Int, probe: Bool, csvRequested: Bool) {
        lines = [
            "# Bus simulation",
            "",
            "Each configuration uses \(count) sessions of \(ticks) ticks (\(number(Double(ticks)/60)) s) at 60 Hz. Every persona uses seeds \(first) through \(first + UInt64(count / 5 - 1)).",
            "",
            "Happiness and swaps per minute are session medians. Recovery is the median wait among successes from the start or after a disruption. Timely returns count scripted disruptions resolved before the next one and within 30 s. A truncated final window with no return is excluded.",
            "",
            "Friction combines cancellations, retargets and guard rejections per queued move. Outside drops divide by all drops. Undo divides by commits. A dash means no opportunities. Timing samples the calling thread inside the simulation step every 64 ticks, with phase set by seed. It excludes bot planning, checks and rendering.",
            "",
            "The monitor checks structural violations, overdue requests and whether an unhappy room offers any action at the first settled tick after each disruption. "
                + (probe
                    ? "It additionally searches for a score increase within three moves. If that fails, it exhausts reachable seating arrangements with the same environment and guard. A higher score found beyond three moves fails the check."
                    : "Run with `--probe` to search each of those positions for an improvement within three moves."),
            "",
        ]
        if csvRequested {
            csv.append(
                "config,persona,seed,happy_percent,commits,queued,cancelled,retargeted,rejected,undos,outside,drops,expired,max_latency,timely,windows,censored,median_recovery_seconds,invariant,stalled,unresolved,optimal,oscillation,p50_us,p99_us"
            )
        }
    }

    mutating func append(_ spec: RunSpec, _ sessions: [Session]) {
        let tune = spec.tuning
        lines += [
            "## \(spec.label)",
            "",
            "Confirm \(tune.confirmTicks), cancel \(tune.cancelTicks), animation \(tune.animTicks), buffer \(tune.bufferTicks) ticks. \(tune.append ? "Append" : "Replace") on retouch.",
            "",
            "| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |",
            "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
        ]
        var shares: [Persona: Double] = [:]
        var highCPU = 0.0
        var recovered = 0
        var attempts = 0
        var oscillation = 0
        for persona in Persona.allCases {
            let rows = sessions.filter { $0.persona == persona }
            let happy = median(rows.map { $0.happyPct })
            shares[persona] = happy
            let samples = rows.flatMap { $0.cpu }.sorted()
            let p99 = cpu(samples, 99)
            highCPU = max(highCPU, p99)
            let waits = rows.flatMap { $0.recoveryTicks }.map { Double($0) / 60 }
            let successes = rows.reduce(0) { $0 + $1.successes }
            let windows = rows.reduce(0) { $0 + $1.disruptions }
            let rate = median(rows.map { Double($0.metrics.committed) * 3600 / Double(spec.ticks) })
            let worst = rows.map { $0.metrics.maxLatency }.max() ?? 0
            func total(_ key: KeyPath<Metrics, Int>) -> Int {
                rows.reduce(0) { $0 + $1.metrics[keyPath: key] }
            }
            let friction = total(\.cancelled) + total(\.retargeted) + total(\.guardRejected)
            let row: [String] = [
                persona.rawValue, number(happy) + "%",
                waits.isEmpty ? "—" : number(median(waits)) + " s",
                percent(successes, windows), number(rate), percent(friction, total(\.queued)),
                percent(total(\.outside), total(\.drops)), percent(total(\.undos), total(\.committed)),
                worst == 0 ? "—" : "\(worst) ticks",
                number(cpu(samples, 50)) + " / " + number(p99),
            ]
            lines.append("| " + row.joined(separator: " | ") + " |")
            if persona == .minimum {
                recovered = successes
                attempts = windows
            }
            if persona == .greedy { oscillation = rows.reduce(0) { $0 + $1.oscillations } }
        }
        let violations = sessions.reduce(0) { $0 + $1.violations }
        let stalls = sessions.reduce(0) { $0 + $1.softlocks }
        let unresolved = sessions.reduce(0) { $0 + $1.unresolved }
        let optimal = sessions.reduce(0) { $0 + $1.optimal }
        let repeated = sessions.reduce(0) { $0 + $1.oscillations }
        let greedy = shares[.greedy, default: 0]
        let gap = greedy - shares[.random, default: 0]
        let informedFloor = min(greedy, shares[.minimum, default: 0])
        let spam = shares[.griefer, default: 0]
        let idling = shares[.idle, default: 0]
        let cycles = ratio(oscillation, sessions.count / 5)
        let censored = sessions.reduce(0) { $0 + $1.censored }
        let checks: [(Bool, String)] = [
            (
                violations == 0 && stalls == 0 && unresolved == 0,
                "\(violations) sessions with invariant or latency failures, \(stalls) stall or no-move findings, \(spec.probe ? String(unresolved) : "unmeasured") unresolved searches"
            ),
            (idling <= 30, "Idle happiness \(number(idling))% (ceiling 30%)"),
            (gap >= 20, "Greedy advantage over random \(number(gap)) percentage points (floor 20)"),
            (
                attempts > 0 && ratio(recovered, attempts) >= 95,
                "Minimum-swap timely returns \(recovered)/\(attempts) (floor 95%)"
            ),
            (
                spam <= informedFloor,
                "Griefer happiness \(number(spam))% versus the lower informed median of \(number(informedFloor))%"
            ),
            (cycles <= 1, "Greedy sessions with a repeated pair \(number(cycles))% (ceiling 1%)"),
            (highCPU <= 1000, "Worst persona p99 \(number(highCPU)) µs (ceiling 1,000 µs)"),
        ]
        failure = failure || !checks[0].0
        missed = missed || checks.contains { !$0.0 }
        lines += ["", "### S2 observations", ""]
        for (ok, detail) in checks { lines.append("- \(ok ? "Pass" : "Review") · \(detail)") }
        lines += [
            "",
            "\(repeated) sessions across all personas repeated a pair three times within 10 s. \(censored) shortened windows were excluded.",
            "",
        ]
        if spec.probe {
            lines += [
                "The solver found \(optimal) unhappy positions where legal moves could never improve the score before the next environment change.",
                "",
            ]
        }
        if repeated + stalls + violations + unresolved + optimal > 0 {
            lines += [
                "Each run saves reduced traces in `replays/seeds/` by persona, seed, configuration and finding.",
                "",
            ]
        }
        if !csv.isEmpty {
            for r in sessions {
                let m = r.metrics
                let samples = r.cpu.sorted()
                let counts = [
                    m.committed, m.queued, m.cancelled, m.retargeted, m.guardRejected,
                    m.undos, m.outside, m.drops, m.expired, m.maxLatency,
                    r.successes, r.disruptions, r.censored,
                ]
                let waits = r.recoveryTicks.map { Double($0) / 60 }
                var fields = [spec.label, r.persona.rawValue, String(r.seed), number(r.happyPct)]
                fields += counts.map(String.init)
                fields += [
                    waits.isEmpty ? "" : number(median(waits)), String(r.violations), String(r.softlocks),
                    String(r.unresolved), String(r.optimal), String(r.oscillations), number(cpu(samples, 50)),
                    number(cpu(samples, 99)),
                ]
                csv.append(fields.joined(separator: ","))
            }
        }
    }
}

extension Report {
    /// The adaptive players see different worlds once their first choices diverge.
    /// This control repeats identical raw taps on a fresh bus for each observation.
    mutating func compareTraces(_ configurations: [RunSpec], seed: UInt64) {
        let reference = State(seed: seed)
        for who in Species.allCases {
            let seats = SeatID.all.filter { reference.canMove(who, to: $0) }
            guard seats.count >= 2 else { continue }
            lines += [
                "## Identical input trials",
                "",
                "Using seed \(seed), each trial starts with a legal drag to one seat. A second touch arrives 1 through 22 ticks later, once at each delay on a fresh bus. Each column counts how many of the 22 attempts achieved its intended effect. These are deliberately late inputs, so the counts measure forgiveness. Human cancellation rates still require a playtest.",
                "",
                "| Configuration | Confirm | Cancel | Retarget | Drop again on a second seat |",
                "| --- | ---: | ---: | ---: | ---: |",
            ]
            for spec in configurations {
                let actions: [InputEvent] = [
                    .confirm(who), .cancel(who), .retarget(who, seats[1]), .drop(who, seats[1]),
                ]
                var accepted = Array(repeating: 0, count: actions.count)
                for (index, touch) in actions.enumerated() {
                    for delay in 1...22 {
                        var s = State(seed: seed, tuning: spec.tuning, commitGuard: spec.guarded)
                        s.advance([.drop(who, seats[0])])
                        for _ in 1..<delay { s.advance() }
                        s.advance([touch])
                        let confirmed = s.swaps.first?.confirmed == true
                        while s.tick < 2 * Ride.maxLatencyTicks { s.advance() }
                        let met = [
                            confirmed, s.metrics.cancelled == 1 && s.metrics.committed == 0,
                            s.metrics.retargeted == 1 && s.seating.seat(of: who) == seats[1],
                            s.seating.seat(of: who) == seats[1] && s.metrics.committed == 1,
                        ]
                        if met[index] { accepted[index] += 1 }
                    }
                }
                lines.append("| \(spec.label) | " + accepted.map(String.init).joined(separator: " | ") + " |")
            }
            return
        }
        lines.append("No rider had two valid targets on the initial bus. Identical input trials unavailable.")
        failure = true
    }
}
