import Foundation
import QuartzCore

/// Record main-thread spans, queue delay and player work separately.
/// Worker time is not render-thread time.
enum ClarityTiming {
    private static let enabled = ProcessInfo.processInfo.arguments.contains {
        ["-qaPerformance", "-qaStress", "-qaClarity"].contains($0)
    }
    private static let lock = NSLock()
    private static var observations = [String: [Double]]()
    private static var slow = [[String: String]]()

    static func record(_ name: String, since start: Double) {
        guard enabled else { return }
        let end = CACurrentMediaTime()
        let ms = (end - start) * 1000
        lock.lock()
        defer { lock.unlock() }
        observations[name, default: []].append(ms)
        if ms > 10 {
            slow.append(["name": name, "end": String(end), "ms": String(ms)])
        }
    }

    static func export(to documents: URL) throws {
        lock.lock()
        let samplesByName = observations
        let longSpans = slow
        lock.unlock()
        let groups = samplesByName.mapValues { samples -> [String: Double] in
            let sorted = samples.sorted()
            return [
                "count": Double(sorted.count), "max": sorted.last ?? 0,
                "p95": sorted[max(0, Int(ceil(0.95 * Double(sorted.count))) - 1)],
                "over33": Double(samples.filter { $0 > 33 }.count),
            ]
        }
        let data = try JSONSerialization.data(
            withJSONObject: ["tasks": groups, "over10ms": longSpans], options: [.sortedKeys])
        try data.write(to: documents.appendingPathComponent("ClarityTiming.json"), options: .atomic)
    }
}
