import Foundation
import os
import QuartzCore

/// Sole owner of the evolving room. SpriteKit receives snapshots and emits commands.
final class RideSession {
    private(set) var state = State()
    private(set) var invariantViolations = 0
    private var rules = RideRules()
    private var hintEpoch = 0
    private var searching = false
    private static let searchQueue = DispatchQueue(label: "SeatSwarm.hints", qos: .utility)
    private var history = RideHistory()
    // Rewinding a seat exchange restores the simulation trace, never spent
    // Rush time or the fact that assistance was used on this attempt.
    private(set) var undos = 0
    private(set) var earnedRipple = false
    private(set) var rushClock: RushClock?

    func beginRush(_ wave: RushWave) {
        precondition(state.tick == 0 && state.stage.fingerprint == wave.stage.fingerprint)
        rushClock = wave.clock
    }

    func grant(_ bonus: RippleBonus) {
        earnedRipple = true
        rushClock?.grant(bonus)
    }

    /// Count the tick after processing all its landings. This preserves
    /// both a last-tick save and a last-tick sweep.
    func consumeRushTick() {
        rushClock?.advance()
    }

    var canUndo: Bool { history.depth > 0 }
    func undo(_ commands: inout [Command]) -> Bool {
        guard let point = history.rewind(commands: &commands) else { return false }
        undos += 1
        hintEpoch &+= 1
        (state, rules) = point
        return true
    }
    var settledTicks: Int { rules.settledTicks }
    var firstHappyTick: Int? { rules.firstHappyTick }
    var finished: Bool {
        if let rushClock { return state.happy || rushClock.expired || state.ended }
        return rules.finished(state)
    }
    var swaps: Int { state.metrics.committed }
    var canFastForward: Bool { RideRules.canFastForward(state) }
    var nextWaveTick: Int? { RideRules.nextWaveTick(state) }

    func hint(idle: Int, enabled: Bool, requested: Bool = false) -> RideHint? {
        let span = ClarityTiming.begin("hint")
        os_signpost(.begin, log: BuildOptions.log, name: "Hint presentation")
        defer {
            os_signpost(.end, log: BuildOptions.log, name: "Hint presentation")
            span.end()
        }
        let visible = rules.hint(
            state, idle: idle, enabled: enabled, requested: requested, deferSearch: true)
        // Keep a cause visible while looking for a trail. Only one snapshot
        // may be outstanding. The completion must belong to this exact room.
        if rules.searchNeeded && !searching {
            searching = true
            let epoch = hintEpoch
            let snapshot = state
            Self.searchQueue.async { [weak self] in
                os_signpost(.begin, log: BuildOptions.log, name: "Hint search")
                let answer = RideRules.recommendation(snapshot)
                os_signpost(.end, log: BuildOptions.log, name: "Hint search")
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    self.searching = false
                    if self.hintEpoch == epoch { self.rules.cacheHint(answer) }
                }
            }
        }
        return visible
    }

    func start(_ stage: StageDefinition, seed: UInt64, tuning: Tuning, guarded: Bool, systemic: Bool) {
        hintEpoch &+= 1
        rules = RideRules()
        history = RideHistory()
        undos = 0
        earnedRipple = false
        rushClock = nil
        invariantViolations = 0
        state = State(
            stage: stage, seed: seed, tuning: tuning, commitGuard: guarded, exteriorSystemic: systemic)
    }
    func dispatch(_ events: [InputEvent]) {
        guard !state.ended else { return }
        history.willStep(events, state: state, rules: rules)
        let priorUndos = state.metrics.undos
        state.advance(events)
        undos += state.metrics.undos - priorUndos
        if state.disruption || !state.lastCommits.isEmpty || priorUndos != state.metrics.undos {
            hintEpoch &+= 1
        }
        rules.observe(state)
        history.didStep(state)
        // A sampled diagnostic survives optimized builds. Also check state
        // transitions on the exact input, disruption and landing ticks.
        if !events.isEmpty || state.disruption || !state.lastCommits.isEmpty
            || state.tick.isMultiple(of: Ride.hz) || state.ended
        {
            invariantViolations += state.violations().count
        }
    }

    func trace(_ log: [Command]) -> Replay {
        if state.stage.id == 0 {
            return Replay(
                seed: state.seed, tuning: state.tuning, commitGuard: state.commitGuard, inputs: log,
                ticks: state.tick)
        }
        return Replay(
            stage: state.stage, seed: state.seed, tuning: state.tuning, commitGuard: state.commitGuard,
            inputs: log, ticks: state.tick, exteriorSystemic: state.exteriorSystemic,
            handoffTick: state.handoffTick)
    }
}

extension RideSession {
    static var snapshotURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("PausedRide.json")
    }

    private static func readSnapshot() throws -> RideSnapshot {
        let url = snapshotURL
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize
        guard let size, size <= RideSnapshot.byteLimit else { throw Validation.input }
        return try RideSnapshot.decode(Data(contentsOf: url))
    }

    static var savedStageID: Int? { try? readSnapshot().stageID }

    /// Write synchronously at the pause boundary, before iOS can suspend the process.
    func saveSnapshot(_ commands: [Command], pending: [InputEvent] = []) {
        guard state.stage.id != 0, !finished else { return }
        os_signpost(.begin, log: BuildOptions.log, name: "Checkpoint write")
        defer { os_signpost(.end, log: BuildOptions.log, name: "Checkpoint write") }
        do {
            let bytes = try RideSnapshot.capture(
                state, trace: trace(commands), pending: pending, undos: undos, earnedRipple: earnedRipple)
            try bytes.write(to: Self.snapshotURL, options: .atomic)
        } catch {
            print("Could not save the paused ride", error)
        }
    }

    func resumeSnapshot() -> (commands: [Command], pending: [InputEvent])? {
        guard let saved = try? Self.readSnapshot(), saved.stageID == state.stage.id else { return nil }
        var old: (stage: StageDefinition, mask: [Int])?
        if saved.needsArchive {
            guard
                let file = Bundle.main.url(
                    forResource: "routes-v05", withExtension: "json", subdirectory: "content")
            else { return nil }
            old = try? StageCatalog.archiveV5(at: file)[state.stage.id]
        }
        guard
            let restored = try? saved.restore(
                stage: state.stage, prior: old?.stage, oldMask: old?.mask ?? [])
        else { return nil }
        hintEpoch &+= 1
        history = restored.history
        state = restored.room
        rules = restored.rules
        undos = max(saved.undos ?? 0, state.metrics.undos)
        earnedRipple = saved.earnedRipple ?? false
        return (restored.commands, restored.pending)
    }

    func clearSnapshot() {
        guard Self.savedStageID == state.stage.id else { return }
        do {
            try FileManager.default.removeItem(at: Self.snapshotURL)
        } catch {
            print("Could not clear the paused ride", error)
        }
    }
}
