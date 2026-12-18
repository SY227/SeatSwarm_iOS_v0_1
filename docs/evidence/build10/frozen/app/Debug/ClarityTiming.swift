import Darwin
import Foundation
import QuartzCore
import os.signpost

/// Only the SpriteKit callback supplies frame time. Media time measures work, never cadence.
struct FrameStamp: Encodable {
    let frame: TimeInterval
    let tick: Int

    init(_ currentTime: TimeInterval, tick: Int) {
        self.frame = currentTime
        self.tick = tick
        ClarityTiming.advance(to: tick)
    }
}

enum ClarityTiming {
    private static let enabled = ProcessInfo.processInfo.arguments.contains {
        ["-qaPerformance", "-qaStress", "-qaClarity", "-qaPrewarm"].contains($0)
    }
    private static let lock = NSLock()
    private static var observations = [String: [Double]]()
    private static var slow = [[String: Any]]()
    private static var counters = [
        "missesDuringPlay": 0, "rendersDuringPlay": 0, "playersDuringPlay": 0, "staleCues": 0,
    ]
    private static var tick = 0
    private static var playing = false
    private static var enteredPlay = false
    private static let log = OSLog(subsystem: "SeatSwarm", category: .pointsOfInterest)

    static var isPlaying: Bool {
        get {
            guard enabled else { return false }
            lock.lock()
            defer { lock.unlock() }
            return playing
        }
        set {
            guard enabled else { return }
            lock.lock()
            playing = newValue
            if newValue { enteredPlay = true }
            lock.unlock()
        }
    }

    static func advance(to value: Int) {
        guard enabled else { return }
        lock.lock()
        tick = value
        lock.unlock()
    }

    static func count(_ name: String) {
        guard enabled else { return }
        lock.lock()
        counters[name, default: 0] += 1
        lock.unlock()
    }

    struct Span {
        let name: StaticString
        let id: OSSignpostID
        let start: Double

        func end() {
            os_signpost(.end, log: ClarityTiming.log, name: name, signpostID: id)
            if ClarityTiming.enabled { ClarityTiming.record(name.description, since: start) }
        }
    }

    // Bound each phase by actual SpriteKit callbacks. A missed callback can
    // never turn the interval between two updates into a measured job.
    struct ScenePhases {
        private var actions: Span?
        private var simulation: Span?

        mutating func afterUpdate() {
            guard ClarityTiming.enabled else { return }
            actions = ClarityTiming.begin("Evaluate actions")
            simulation = nil
        }

        mutating func afterActions() {
            guard let current = actions else { return }
            current.end()
            actions = nil
            simulation = ClarityTiming.begin("Physics and constraints")
        }

        mutating func finish() {
            simulation?.end()
            simulation = nil
        }
    }

    static func begin(_ name: StaticString) -> Span {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: name, signpostID: id)
        return Span(name: name, id: id, start: enabled ? CACurrentMediaTime() : 0)
    }

    static func record(_ name: String, since start: Double, thread: String? = nil) {
        guard enabled else { return }
        let end = CACurrentMediaTime()
        let ms = (end - start) * 1000
        lock.lock()
        defer { lock.unlock() }
        // Preserve entry work in the trace. A reset during measured play
        // still counts for the frame budget, including its own preparation.
        let key = !enteredPlay && name == "list" ? "Entry list" : name
        observations[key, default: []].append(ms)
        if ms > 2 {
            slow.append([
                "name": key, "start": start, "end": end, "ms": ms, "tick": tick,
                "thread": thread ?? (Thread.isMainThread ? "main" : Thread.current.name ?? "worker"),
            ])
        }
    }

    static func export(to documents: URL, file: String = "ClarityTiming.json", stages: [Int] = []) throws {
        lock.lock()
        let samplesByName = observations
        let longSpans = slow
        let totals = counters
        lock.unlock()
        let groups = samplesByName.mapValues { samples -> [String: Double] in
            let sorted = samples.sorted()
            return [
                "count": Double(sorted.count), "max": sorted.last ?? 0,
                "p95": sorted[max(0, Int(ceil(0.95 * Double(sorted.count))) - 1)],
                "p99": sorted[max(0, Int(ceil(0.99 * Double(sorted.count))) - 1)],
                "over33": Double(samples.filter { $0 > 33 }.count),
            ]
        }
        var usage = rusage()
        let peakRSS = getrusage(RUSAGE_SELF, &usage) == 0 ? usage.ru_maxrss : -1
        let data = try JSONSerialization.data(
            withJSONObject: [
                "peakRSSBytes": peakRSS,
                "tasks": groups, "over2ms": longSpans, "counters": totals, "stages": stages,
                "audioWait": samplesByName["audioWait"] ?? [], "clock": "SKScene.update",
            ], options: [.sortedKeys])
        try data.write(to: documents.appendingPathComponent(file), options: .atomic)
    }
}
