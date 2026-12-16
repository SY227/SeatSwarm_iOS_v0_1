import Dispatch
import Foundation
import SeatCore
import StageIO
import SeatPersonas

private let usage = """
    SeatSwarm --personas
    SeatSwarm [--sessions 100] [--seed 227] [--ticks 18000] [--guard on|off|both]
              [--variants | --variant V1|V2|V3|V4] [--probe] [--strict] [--jobs N]
              [--report swarm/reports/latest.md] [--csv path]
    SeatSwarm --stages all|bus|1,2,... --sessions 500 [--report swarm/reports/stages.md]
    Run from the project root. Legacy mode counts sessions per configuration. Stage mode
    splits the count equally across the five personas and both guards for each complete stage.
    The guard and variant comparisons share seeds. Every run checks structural and responsiveness
    failures. --probe adds a three-swap search for score improvements. --strict enforces S2.
    """

private struct Options {
    var count = 100
    var selector: String?
    var groupSize: Int { selector == nil ? count : count / guardStates.count }
    var seeds: Int { groupSize / Persona.allCases.count }
    var first: UInt64 = 227
    var ticks = 18000
    var jobs = min(8, ProcessInfo.processInfo.activeProcessorCount)
    var guardStates = [true]
    var variants = ["V1"]
    var strict = false, probe = false
    var report = "swarm/reports/latest.md"
    var csv: String?

    init() throws {
        var args = CommandLine.arguments.dropFirst().makeIterator()
        var guardSet = false, ticksSet = false, reportSet = false
        while let name = args.next() {
            switch name {
            case "--sessions": count = Int(args.next() ?? "") ?? 0
            case "--stages":
                guard let filter = args.next(), !filter.isEmpty else { throw Validation.input }
                selector = filter.lowercased()
            case "--ticks":
                ticksSet = true
                ticks = Int(args.next() ?? "") ?? 0
            case "--jobs": jobs = Int(args.next() ?? "") ?? 0
            case "--seed":
                guard let seed = UInt64(args.next() ?? "") else { throw Validation.input }
                first = seed
            case "--variant": variants = [args.next()?.uppercased() ?? ""]
            case "--variants": variants = ["V1", "V2", "V3", "V4"]
            case "--guard":
                guardSet = true
                switch args.next() {
                case "on": guardStates = [true]
                case "off": guardStates = [false]
                case "both": guardStates = [true, false]
                default: throw Validation.input
                }
            case "--probe": probe = true
            case "--strict": strict = true
            case "--report":
                guard let path = args.next() else { throw Validation.input }
                reportSet = true
                report = path
            case "--csv":
                guard let path = args.next() else { throw Validation.input }
                csv = path
            case "-h", "--help":
                print(usage)
                exit(0)
            default: throw Validation.input
            }
        }
        if selector != nil {
            guard !ticksSet, variants == ["V1"] else { throw Validation.input }
            if !guardSet { guardStates = [true, false] }
            if !reportSet { report = "swarm/reports/stages.md" }
            probe = true
        }
        let cells = Persona.allCases.count * (selector == nil ? 1 : guardStates.count)
        guard (cells...100000).contains(count), count % cells == 0, (1...Ride.duration).contains(ticks),
            (1...128).contains(jobs), first <= UInt64.max - UInt64(seeds - 1),
            report != csv
        else { throw Validation.input }
    }

    func stages() throws -> [StageDefinition] {
        guard let filter = selector else { return [.legacy] }
        let catalog = try StageCatalog.load()
        guard !catalog.isEmpty else { throw Validation.input }
        if filter == "all" { return catalog }
        if let venue = Venue(rawValue: filter) {
            let result = catalog.filter { $0.venue == venue }
            guard !result.isEmpty else { throw Validation.input }
            return result
        }
        let elements = filter.split(separator: ",", omittingEmptySubsequences: false)
        let ids = Set(elements.compactMap { Int($0) })
        let result = catalog.filter { ids.contains($0.id) }
        guard !result.isEmpty, result.count == elements.count else { throw Validation.input }
        return result
    }

    func spec(_ variant: String, _ guarded: Bool, _ stage: StageDefinition) throws -> RunSpec {
        let tuning: Tuning
        switch variant {
        case "V1": tuning = Tuning()
        case "V2":
            tuning = try Tuning(
                bufferTicks: Ride.bufferTicks, confirmTicks: 7, cancelTicks: 9,
                seatGraceTicks: Ride.seatGraceTicks, animTicks: 18)
        case "V3":
            tuning = try Tuning(
                bufferTicks: Ride.bufferTicks, confirmTicks: 18, cancelTicks: 21,
                seatGraceTicks: Ride.seatGraceTicks, animTicks: 30)
        case "V4":
            tuning = try Tuning(
                bufferTicks: Ride.bufferTicks, confirmTicks: Ride.confirmTicks,
                cancelTicks: Ride.cancelTicks, seatGraceTicks: Ride.seatGraceTicks,
                animTicks: Ride.animTicks, append: true)
        default: throw Validation.input
        }
        return RunSpec(
            stage: stage, name: variant, tuning: tuning, guarded: guarded,
            ticks: selector == nil ? ticks : stage.duration, probe: probe)
    }
}

/// In stage mode a worker keeps one venue graph to itself, avoiding contention
/// over Swift array reference counts. Legacy variants still parallelize by seed.
/// Results are collected in catalog order regardless of scheduling.
private final class Batch: @unchecked Sendable {
    private let lock = NSLock()
    private var output: [[Session]] = []
    private var next = 0
    private var failure: Error?

    private func take(_ limit: Int) -> Int? {
        lock.lock()
        defer { lock.unlock() }
        guard failure == nil, next < limit else { return nil }
        defer { next += 1 }
        return next
    }

    func run(_ o: Options, specs: [RunSpec]) throws -> [[Session]] {
        let width = o.selector == nil ? 1 : o.groupSize * o.guardStates.count
        let total = specs.count * o.groupSize / width
        output = Array(repeating: [], count: total)
        let personas = Persona.allCases
        DispatchQueue.concurrentPerform(iterations: min(o.jobs, total)) { _ in
            while let batch = take(total) {
                do {
                    var local: [Session] = []
                    local.reserveCapacity(width)
                    for i in (batch * width)..<((batch + 1) * width) {
                        let spec = specs[i / o.groupSize]
                        let seed = o.first + UInt64(i % o.groupSize / personas.count)
                        local.append(try simulate(spec, seed: seed, persona: personas[i % personas.count]))
                    }
                    lock.lock()
                    output[batch] = local
                    lock.unlock()
                } catch {
                    lock.lock()
                    failure = error
                    lock.unlock()
                    return
                }
            }
        }
        if let failure { throw failure }
        let rows = output.flatMap { $0 }
        return stride(from: 0, to: rows.count, by: o.groupSize).map { Array(rows[$0..<($0 + o.groupSize)]) }
    }
}

private func save(_ lines: [String], to path: String) throws {
    let url = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
}

do {
    if Array(CommandLine.arguments.dropFirst()) == ["--personas"] {
        let report = try LanternSurvey.run(seeds: 200)
        try report.csv.write(toFile: "swarm/reports/lantern-samples.csv", atomically: true, encoding: .utf8)
        exit(report.pass ? 0 : 1)
    }
    let o = try Options()
    var report = Report(
        first: o.first, count: o.groupSize, ticks: o.ticks, probe: o.probe, csvRequested: o.csv != nil)
    var specs = [RunSpec]()
    let stages = try o.stages()
    if o.selector != nil {
        report.beginStages(
            stages.count, perStage: o.count, first: o.first, seeds: o.seeds, guards: o.guardStates.count)
    }
    for stage in stages {
        for variant in o.variants {
            for guardState in o.guardStates {
                specs.append(try o.spec(variant, guardState, stage))
            }
        }
    }
    let results = try Batch().run(o, specs: specs)
    guard specs.count == results.count else { throw Validation.input }
    for (spec, rows) in zip(specs, results) { report.append(spec, rows) }
    if o.selector != nil {
        report.finishStages()
    } else if specs.count > 1 {
        report.compareTraces(specs, seed: o.first)
    }
    try save(report.lines, to: o.report)
    if let csv = o.csv { try save(report.csv, to: csv) }
    print(report.lines.joined(separator: "\n"))
    if report.failure || (o.strict && report.missed) { exit(1) }
} catch {
    FileHandle.standardError.write(Data("SeatSwarm \(error)\n\(usage)\n".utf8))
    exit(2)
}
