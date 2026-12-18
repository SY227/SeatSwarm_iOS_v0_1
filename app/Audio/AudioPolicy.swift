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

/// Ordered chain and cadence commands start a phrase. A replaceable room
/// snapshot can change comfort but cannot replay an old accent.
enum AudioMood: CaseIterable, Equatable {
    case calm, ripple, finale

    static func chain(_ riders: Int) -> AudioMood? {
        riders >= 3 ? .ripple : nil
    }
}

struct MusicPhrase {
    private(set) var mood = AudioMood.calm
    private(set) var release: TimeInterval = 0

    /// A second sweep extends the phrase without restarting the fader.
    @discardableResult
    mutating func start(_ next: AudioMood, at now: TimeInterval) -> Bool {
        if mood == .finale && next == .ripple && now < release { return false }
        let changed = mood != next
        mood = next
        switch next {
        case .calm: release = now
        case .ripple: release = now + 1
        case .finale: release = now + 1.2
        }
        return changed
    }

    mutating func expire(at now: TimeInterval) -> Bool {
        guard mood != .calm, now >= release else { return false }
        return start(.calm, at: now)
    }
}

/// The color and joy layers borrow power from the base. The finale also
/// reserves the crossing sting's share of the same music budget.
struct StemMix {
    static let cadence: Float = 0.52
    let base, color, joy, sting: Float

    init(mood: AudioMood, lead: Float?, comfort: Float?, music: Float) {
        let gain = min(1, max(0, music))
        let accent: (color: Float, joy: Float)
        switch mood {
        case .calm: accent = (0, 0)
        case .ripple: accent = (0.11, 0.05)
        case .finale: accent = (-0.08, 0.16)
        }
        let line = lead.map { min(0.72, max(0, $0 + accent.color)) } ?? 0
        let warmth = comfort.map { min(0.64, max(0, 0.48 * $0 + accent.joy)) } ?? 0
        let reserve = mood == .finale ? Self.cadence : 0
        let bed = sqrt(1 - reserve * reserve) * gain
        base = sqrt(max(0, 1 - line * line - warmth * warmth)) * bed
        color = line * bed
        joy = warmth * bed
        sting = reserve * gain
    }

    var power: Float { base * base + color * color + joy * joy + sting * sting }
}
