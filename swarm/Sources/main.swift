import Dispatch
import Foundation
import SeatCore

private let usage = """
    SeatSwarm [--sessions 100] [--seed 227] [--ticks 18000] [--guard on|off|both]
              [--variants | --variant V1|V2|V3|V4] [--probe] [--strict] [--jobs N]
              [--report swarm/reports/latest.md] [--csv path]
    Run from the project root. The session count is per configuration and must be divisible by five.
    The guard and variant comparisons share seeds. Every run checks structural and responsiveness
    failures. --probe adds a three-swap search for score improvements. --strict enforces S2.
    """

private struct Options {
    var count = 100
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
        while let name = args.next() {
            switch name {
            case "--sessions": count = Int(args.next() ?? "") ?? 0
            case "--ticks": ticks = Int(args.next() ?? "") ?? 0
            case "--jobs": jobs = Int(args.next() ?? "") ?? 0
            case "--seed":
                guard let seed = UInt64(args.next() ?? "") else { throw Validation.input }
                first = seed
            case "--variant": variants = [args.next()?.uppercased() ?? ""]
            case "--variants": variants = ["V1", "V2", "V3", "V4"]
            case "--guard":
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
        guard (5...100000).contains(count), count % 5 == 0, (1...Ride.duration).contains(ticks),
            (1...128).contains(jobs), first <= UInt64.max - UInt64(count / 5 - 1),
            report != csv
        else { throw Validation.input }
    }

    func spec(_ variant: String, _ guarded: Bool) throws -> RunSpec {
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
        return RunSpec(name: variant, tuning: tuning, guarded: guarded, ticks: ticks, probe: probe)
    }
}

/// A fixed pool limits memory use. Merge in job order for repeatable reports across worker counts.
private final class Batch: @unchecked Sendable {
    private let lock = NSLock()
    private var data: [Session?]
    private var failure: Error?

    init(_ size: Int) { data = Array(repeating: nil, count: size) }

    func run(_ options: Options, _ spec: RunSpec) throws -> [Session] {
        let workers = min(options.jobs, options.count)
        DispatchQueue.concurrentPerform(iterations: workers) { worker in
            for i in stride(from: worker, to: options.count, by: workers) {
                do {
                    let row = try simulate(
                        spec, seed: options.first + UInt64(i / 5),
                        persona: Persona.allCases[i % 5])
                    lock.lock()
                    data[i] = row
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
        return data.compactMap { $0 }
    }
}

private func save(_ lines: [String], to path: String) throws {
    let url = URL(fileURLWithPath: path)
    try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try (lines.joined(separator: "\n") + "\n").write(to: url, atomically: true, encoding: .utf8)
}

do {
    let o = try Options()
    var report = Report(
        first: o.first, count: o.count, ticks: o.ticks, probe: o.probe, csvRequested: o.csv != nil)
    var specs = [RunSpec]()
    for variant in o.variants {
        for guardState in o.guardStates {
            let spec = try o.spec(variant, guardState)
            specs.append(spec)
            let rows = try Batch(o.count).run(o, spec)
            report.append(spec, rows)
        }
    }
    if specs.count > 1 { report.compareTraces(specs, seed: o.first) }
    try save(report.lines, to: o.report)
    if let csv = o.csv { try save(report.csv, to: csv) }
    print(report.lines.joined(separator: "\n"))
    if report.failure || (o.strict && report.missed) { exit(1) }
} catch {
    FileHandle.standardError.write(Data("SeatSwarm \(error)\n\(usage)\n".utf8))
    exit(2)
}
