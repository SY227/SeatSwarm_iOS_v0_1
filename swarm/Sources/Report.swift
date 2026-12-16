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
    private var pacing: [String] = []
    private var certificates: [String] = []
    private var findings: [String] = []
    private var greedyCommits = 0
    private var chains = 0
    private var earlyChains = 0
    private var sweeps = 0
    var failure = false
    var missed = false

    init(first: UInt64, count: Int, ticks: Int, probe: Bool, csvRequested: Bool) {
        lines = [
            "# Bus simulation",
            "",
            "Each configuration uses \(count) sessions of \(ticks) ticks (\(number(Double(ticks)/60)) s) at 60 Hz. Every persona uses seeds \(first) through \(first + UInt64(count / Persona.allCases.count - 1)).",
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
        if !spec.campaign {
            lines += [
                "## \(spec.label)",
                "",
                "Confirm \(tune.confirmTicks), cancel \(tune.cancelTicks), animation \(tune.animTicks), buffer \(tune.bufferTicks) ticks. \(tune.append ? "Append" : "Replace") on retouch.",
                "",
                "| Persona | Happy | Recovery | Timely returns | Swaps/min | Friction | Outside | Undo | Longest commit | CPU p50 / p99 (µs) |",
                "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
            ]
        }
        var shares: [Persona: Double] = [:]
        var informed: [String] = []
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
            if !spec.campaign { lines.append("| " + row.joined(separator: " | ") + " |") }
            if spec.campaign && (persona == .greedy || persona == .minimum) {
                informed += [row[2], row[4], row[5]]
            }
            if persona == .minimum {
                // A static room has exactly one challenge, its opening board.
                // Score each seed against the same 30 s limit as a recovery.
                if spec.campaign && spec.stage.timeline.count == 1 && spec.stage.events.isEmpty {
                    recovered = rows.filter { ($0.recoveryTicks.first ?? Int.max) <= 30 * Ride.hz }.count
                    attempts = rows.count
                } else {
                    recovered = successes
                    attempts = windows
                }
            }
            if persona == .greedy {
                oscillation = rows.reduce(0) { $0 + $1.oscillations }
                if spec.stage.id >= 9 {
                    greedyCommits += total(\.committed)
                    chains += rows.reduce(0) { $0 + $1.chains }
                    sweeps += rows.reduce(0) { $0 + $1.sweeps }
                } else if spec.campaign && spec.stage.id <= 4 {
                    earlyChains += rows.reduce(0) { $0 + $1.chains }
                }
            }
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
        let cycles = ratio(oscillation, sessions.count / Persona.allCases.count)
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
        if spec.campaign {
            let label = "\(spec.stage.id) · \(spec.stage.venue.rawValue) | \(spec.guarded ? "On" : "Off")"
            let solutions = sessions.filter { $0.persona == .minimum }
            let route = solutions.first?.route ?? []
            let valid =
                solutions.allSatisfy { $0.route.count == $0.disruptions + 1 && !$0.route.contains(-1) }
                && !route.isEmpty
            if !valid { failure = true; findings.append("- \(spec.label) missed a solver window.") }
            let status = checks.allSatisfy { $0.0 } && valid ? "Pass" : "Review"
            for (ok, detail) in checks where !ok { findings.append("- \(spec.label) · \(detail)") }
            let happiness = Persona.allCases.map { number(shares[$0, default: 0]) }.joined(separator: " | ")
            lines.append("| \(label) | \(spec.ticks / Ride.hz) | \(happiness) | \(status) |")
            pacing.append("| \(label) | " + informed.joined(separator: " | ") + " | \(number(highCPU)) |")
            let checksRun = sessions.reduce(0) { $0 + $1.checks }
            let solved = solutions.reduce(0) { $0 + $1.route.filter { $0 >= 0 }.count }
            let total = solutions.reduce(0) { $0 + $1.route.count }
            let moves = route.map { $0 < 0 ? "×" : String($0) }.joined(separator: " · ")
            certificates.append(
                "| \(label) | \(moves) | \(solved)/\(total) | \(checksRun) | \(stalls + unresolved) | \(violations) |"
            )
            appendCSV(spec, sessions)
            return
        }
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
        appendCSV(spec, sessions)
    }

    mutating func appendCSV(_ spec: RunSpec, _ sessions: [Session]) {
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
            let seats = reference.graph.ids.filter { reference.canMove(who, to: $0) }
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

extension Report {
    mutating func beginStages(_ stages: Int, perStage: Int, first: UInt64, seeds: Int, guards: Int) {
        lines = [
            "# Stage swarm",
            "",
            "Stage count \(stages) × \(perStage) complete sessions = \(stages * perStage) simulations. Each stage uses \(guards) guard configurations × \(Persona.allCases.count) personas × \(seeds) seeds (\(first)–\(first + UInt64(seeds-1))).",
            "",
            "All runs use the systemic exterior and the default V1 coyote time and input buffering. Each row reports median happy time as a percentage. S2 requires no structural, latency, stall or solver findings, idle ≤30%, greedy ≥20 percentage points above random, at least 95% timely min-swap recoveries (first solve within 30 s for a static room), griefer at or below both informed medians, greedy cycles ≤1% and p99 step CPU ≤1 ms.",
            "",
            "| Stage | Guard | Seconds | Random | Greedy | Min-swap | Idle | Griefer | S2 |",
            "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |",
        ]
    }

    mutating func finishStages() {
        lines +=
            [
                "", "## Pacing", "",
                "G is greedy. M is min-swap. Recovery is the median wait for happiness among successful returns before the next change and within 30 seconds, including the start. A room that stays happy needs no time to recover. Rates are median commits per minute. Friction is cancellations, retargets and rejections per queued swap. A dash means no opportunities. The 4–12 swaps per minute pacing target guides playtesting.",
                "",
                "CPU is the largest persona p99 in microseconds sampled every 64 ticks on the simulation thread. This excludes bot planning, solver checks and drawing.",
                "",
                "| Stage | Guard | G recovery | G rate | G friction | M recovery | M rate | M friction | CPU µs |",
                "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
            ] + pacing + [
                "", "## Solver certificates", "",
                "The first seed’s sequence counts committed swaps to happiness at the start and after each change. A zero means the room was already happy. The certificate counts successful intervals over all min-swap seeds. Every move uses the input queue and must complete before the next change or stage end.",
                "",
                "For all five personas the solver looks for an improvement within three legal exchanges at the first settled unhappy position after a change, commit or undo. These checks cover the positions visited in this run. Blocks include overdue work, no legal moves or no route to improvement. Faults count sessions with invariant or release latency violations. Reproduction logs for failures go to `replays/seeds/`.",
                "",
                "| Stage | Guard | Swaps by interval | Certified | Probes | Blocks | Faults |",
                "| --- | --- | --- | ---: | ---: | ---: | ---: |",
            ] + certificates
        if earlyChains != 0 {
            failure = true
            findings.append("- Unexpected chains at stops 1–4: \(earlyChains)")
        }
        if greedyCommits > 0 {
            lines += [
                "", "## Landing feedback · S-K", "",
                "Greedy persona, sampled stops from 9 onward. \(chains) chain reactions in \(greedyCommits) commits (\(percent(chains, greedyCommits)), design target 10–30%). \(sweeps) involved at least three riders. Chains on sampled stops 1–4: \(earlyChains).",
                "",
                "Counts use the same committed state diff as SpriteKit. One exchange must fulfill the last required wish for at least two riders. Cosmetic effects are excluded from simulation timing and scoring.",
            ]
        }
        if !findings.isEmpty { lines += ["", "## Findings", ""] + findings }
        lines += [
            "", "S2 result · \(failure || missed ? "Review findings" : "All sampled stages met the checks").",
        ]
    }
}
