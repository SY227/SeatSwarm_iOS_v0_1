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
    private static var timeline = [[String: Any]]()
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

    // Only the SpriteKit main thread owns these records. An interval ends
    // at the next update, so even UIKit and input work between callbacks
    // counts. The CPU clock excludes time the simulator was descheduled.
    private struct WorkSpan: Encodable {
        let name: String
        let thread = "main"
        let tick: Int
        let startMS, endMS: Double
    }

    private struct FrameWork: Encodable {
        let index, tick: Int
        let wallMS, appMS: Double
        let spans: [WorkSpan]
    }

    private struct WorkFile: Encodable {
        let clock = "SKScene.update"
        let workClock = "CLOCK_THREAD_CPUTIME_ID"
        var frames = [FrameWork]()
    }

    private final class OpenFrame {
        let stamp: FrameStamp
        let start: UInt64
        var boundary: UInt64
        var renderStart: UInt64?
        var spans = [WorkSpan]()

        init(_ stamp: FrameStamp, cpu: UInt64) {
            self.stamp = stamp
            start = cpu
            boundary = cpu
        }

        func offset(_ cpu: UInt64) -> Double {
            Double(cpu - start) / 1_000_000
        }

        func add(_ name: String, from a: UInt64, to b: UInt64) {
            let span = WorkSpan(name: name, tick: stamp.tick, startMS: offset(a), endMS: offset(b))
            spans.append(span)
        }

        func close(_ name: String, at cpu: UInt64) {
            add(name, from: boundary, to: cpu)
            boundary = cpu
        }
    }

    private static var openFrame: OpenFrame?
    private static var work = WorkFile()

    private static func cpuNow() -> UInt64 {
        clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
    }

    static func beginFrame(_ stamp: FrameStamp) {
        precondition(Thread.isMainThread)
        let cpu = cpuNow()
        if let previous = openFrame {
            previous.close("Main between callbacks", at: cpu)
            // All spans share one CPU axis. Count the union once, including
            // overlapping actions, physics, render preparation and subjobs.
            let row = FrameWork(
                index: work.frames.count, tick: previous.stamp.tick,
                wallMS: (stamp.frame - previous.stamp.frame) * 1000,
                appMS: previous.offset(cpu), spans: previous.spans)
            work.frames.append(row)
        }
        openFrame = OpenFrame(stamp, cpu: cpu)
    }

    static func exportFrames(to documents: URL, stamps: Int) throws {
        precondition(Thread.isMainThread)
        guard openFrame != nil, stamps >= 2, work.frames.count == stamps - 1 else {
            throw CocoaError(.fileWriteUnknown)
        }
        openFrame = nil
        let url = documents.appendingPathComponent("FrameWork.json")
        try JSONEncoder().encode(work).write(to: url, options: .atomic)
        work = WorkFile()
    }

    struct Span {
        let name: StaticString
        let id: OSSignpostID
        let start: Double
        let cpuStart: UInt64?

        func end(cue: String? = nil) {
            if let cpuStart, Thread.isMainThread, let frame = ClarityTiming.openFrame {
                frame.add(name.description, from: cpuStart, to: ClarityTiming.cpuNow())
            }
            os_signpost(.end, log: ClarityTiming.log, name: name, signpostID: id)
            if ClarityTiming.enabled { ClarityTiming.record(name.description, since: start, cue: cue) }
        }
    }

    // Use the same boundary sample on both sides of a phase change. A
    // missing callback leaves a missing phase and fails the capture audit.
    struct ScenePhases {
        private var actions: Span?
        private var simulation: Span?
        private var render: Span?

        mutating func afterUpdate() {
            render = ClarityTiming.begin("SKView render preparation", phase: true)
            guard ClarityTiming.enabled else { return }
            if let frame = ClarityTiming.openFrame {
                frame.close("Frame update", at: ClarityTiming.cpuNow())
                frame.renderStart = frame.boundary
            }
            actions = ClarityTiming.begin("Evaluate actions", phase: true)
            simulation = nil
        }

        mutating func afterActions() {
            guard let current = actions else { return }
            ClarityTiming.openFrame?.close("Evaluate actions", at: ClarityTiming.cpuNow())
            current.end()
            actions = nil
            simulation = ClarityTiming.begin("Physics and constraints", phase: true)
        }

        mutating func finish() {
            if let frame = ClarityTiming.openFrame, let start = frame.renderStart, simulation != nil {
                let end = ClarityTiming.cpuNow()
                frame.close("Physics and constraints", at: end)
                frame.add("SKView render preparation", from: start, to: end)
                frame.renderStart = nil
            }
            simulation?.end()
            simulation = nil
            render?.end()
            render = nil
        }
    }

    static func begin(_ name: StaticString, phase: Bool = false) -> Span {
        let id = OSSignpostID(log: log)
        os_signpost(.begin, log: log, name: name, signpostID: id)
        let measure = enabled && !phase && Thread.isMainThread && openFrame != nil
        let start = enabled ? CACurrentMediaTime() : 0
        return Span(name: name, id: id, start: start, cpuStart: measure ? cpuNow() : nil)
    }

    static func record(_ name: String, since start: Double, thread: String? = nil, cue: String? = nil) {
        guard enabled else { return }
        let end = CACurrentMediaTime()
        let ms = (end - start) * 1000
        lock.lock()
        defer { lock.unlock() }
        // Preserve entry work in the trace. A reset during measured play
        // still counts for the frame budget, including its own preparation.
        let key = !enteredPlay && name == "list" ? "Entry list" : name
        observations[key, default: []].append(ms)
        let worker = thread ?? (Thread.isMainThread ? "main" : Thread.current.name ?? "worker")
        if ms > 2 || cue != nil || worker == "Seat Swarm Audio" {
            var row: [String: Any] = [
                "name": key, "start": start, "end": end, "ms": ms, "tick": tick, "thread": worker,
            ]
            row["cue"] = cue
            timeline.append(row)
        }
    }

    static func export(to documents: URL, file: String = "ClarityTiming.json", stages: [Int] = []) throws {
        lock.lock()
        let samplesByName = observations
        let events = timeline
        let totals = counters
        lock.unlock()
        // All records use the same media clock. Include sub-2 ms work on
        // the audio loop so a cue can be matched to its preceding work.
        let longSpans = events.filter { ($0["ms"] as? Double ?? 0) > 2 }
        let cueTrace = events.filter { $0["name"] as? String == "audioWait" }
        let audioWork = events.filter {
            $0["thread"] as? String == "Seat Swarm Audio" && $0["name"] as? String != "audioWait"
        }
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
                "cueTrace": cueTrace, "audioWork": audioWork,
                "audioWait": samplesByName["audioWait"] ?? [], "clock": "SKScene.update",
            ], options: [.sortedKeys])
        try data.write(to: documents.appendingPathComponent(file), options: .atomic)
    }
}
