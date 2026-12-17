import Foundation

/// One pending value and one drain token, regardless of producer frequency.
/// A boundary invalidates any outstanding callback from the previous room.
final class LatestSnapshot<Value> {
    private let lock = NSLock()
    private var pending: Value?
    private var generation: UInt64 = 0

    func offer(_ value: Value) -> UInt64? {
        lock.lock()
        defer { lock.unlock() }
        let wake = pending == nil
        pending = value
        guard wake else { return nil }
        generation &+= 1
        return generation
    }

    func take(_ token: UInt64) -> Value? {
        lock.lock()
        defer { lock.unlock() }
        guard generation == token else { return nil }
        let value = pending
        pending = nil
        return value
    }

    func clear() {
        lock.lock()
        pending = nil
        lock.unlock()
    }
}

enum CueDeadline {
    // Music and cadence travel on the score path. The final swell is protected.
    static func stale(_ name: String, requestedAt: Double, now: Double) -> Bool {
        name != "happy" && now > requestedAt + 0.150
    }
}
