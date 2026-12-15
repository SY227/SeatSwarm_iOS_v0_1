public struct Replay: Codable {
    public let version: Int, seed: UInt64, venueId: String, tuning: Tuning, commitGuard: Bool
    public let inputs: [Command], ticks: Int
    public init(seed: UInt64, tuning: Tuning, commitGuard: Bool, inputs: [Command], ticks: Int) {
        version = 1; venueId = "bus"
        self.seed = seed; self.tuning = tuning; self.commitGuard = commitGuard
        self.inputs = inputs; self.ticks = ticks
    }
    /// Replay v1 has ASCII-only keys and values. Check wire bytes before
    /// Foundation decoding. Swift 6.0.3 can trap on damaged UTF-8 object keys.
    public static func validBytes(_ bytes: [UInt8]) -> Bool {
        guard bytes.count <= 16_000_000 else { return false }
        var depth = 0, quoted = false
        for b in bytes {
            if b == 34 { quoted.toggle(); continue }
            if quoted {
                if b < 32 || b > 126 || b == 92 { return false }
                continue
            }
            switch b {
            case 123, 91: depth += 1
            case 125, 93: depth -= 1
            case 92: return false
            case 9, 10, 13, 32...126: break
            default: return false
            }
            if depth < 0 || depth > 20 { return false }
        }
        return depth == 0 && !quoted
    }
    public func validate() throws {
        guard version == 1, venueId == "bus" else { throw Validation.version }
        guard (0...State.duration).contains(ticks), inputs.count <= 100_000 else { throw Validation.input }
        var last = 1
        for command in inputs {
            guard command.tick >= last && command.tick <= ticks else { throw Validation.input }
            last = command.tick
            switch command.event {
            case .drop(_, let seat), .retarget(_, let seat):
                if !seat.valid { throw Validation.input }
            default: break
            }
        }
    }
    public func hashes() -> [UInt64] {
        guard (try? validate()) != nil else { return [] }
        var s = State(seed: seed, tuning: tuning, commitGuard: commitGuard)
        var log = [UInt64](), index = 0
        log.reserveCapacity(ticks)
        while s.tick < ticks {
            var events = [InputEvent]()
            while index < inputs.count && inputs[index].tick == s.tick + 1 {
                events.append(inputs[index].event); index += 1
            }
            s.advance(events)
            log.append(s.hash)
        }
        return log
    }
}

extension State {
    /// Canonical word stream, with explicit boundaries. Does not use Swift's randomized Hasher.
    public var hash: UInt64 {
        var value: UInt64 = 14695981039346656037
        func word(_ n: UInt64) { value = (value ^ n) &* 1099511628211 }
        func add(_ n: Int) { word(UInt64(truncatingIfNeeded: n)) }
        word(seed); add(tick); add(commitGuard ? 1 : 0); add(cursor); add(lastChange)
        add(tuning.bufferTicks); add(tuning.confirmTicks); add(tuning.cancelTicks)
        add(tuning.animTicks); add(tuning.seatGraceTicks); add(tuning.append ? 1 : 0)
        add(sun ?? -1); add(noisyRow ?? -1)
        add(warning?.rawValue ?? -1); add(event?.rawValue ?? -1)
        word(seating.key)
        for who in Species.allCases {
            switch seating.location(who) {
            case .departed: add(-2)
            case .waiting: add(-1)
            case .seated(let i): add(i.raw)
            }
            add(Int(satisfaction(who)))
        }
        for i in SeatID.all { add(seating.locked(i) ? 1 : 0); add(recent[i.raw]) }
        add(swaps.count)
        for s in swaps {
            add(s.move.mover.rawValue); add(s.move.from.raw); add(s.move.to.raw)
            add(s.released); add(s.committing ? 1 : 0); add(s.confirmed ? 1 : 0)
        }
        add(intents.count)
        for item in intents { add(item.at); add(item.ready); add(item.who.rawValue); add(item.to.raw) }
        add(undoPending ? 1 : 0); add(history.count)
        for old in history { word(old.key) }
        add(score); add(happy ? 1 : 0); add(metrics.happyTicks); add(metrics.committed)
        add(metrics.queued); add(metrics.undos); add(metrics.outside); add(metrics.maxLatency)
        add(metrics.cancelled); add(metrics.guardRejected); add(metrics.expired); add(metrics.drops)
        add(metrics.retargeted)
        return value
    }
}
