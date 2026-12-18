import SeatCore
import SeatFlow

/// A fresh bot sees the current room only. Vary thinking time, which end of
/// a swap gets dragged, and a mistaken drop on half the final waves. The
/// next decision must recover from that real placement without a reset.
public enum RemixSwarm {
    public static func play(_ puzzle: VerifiedRemix, seed: UInt64) throws -> UInt64 {
        let stage = puzzle.stage
        var room = State(stage: stage, seed: seed, commitGuard: false)
        var progress = RideRules()
        var rng = RNG(seed: seed)
        var commands = [Command]()
        var next = Ride.hz + rng.next(Ride.hz)
        var mistake = seed.isMultiple(of: 2)
        var waves = 0
        while !progress.finished(room) {
            var inputs = [InputEvent]()
            if !room.happy, room.tick >= next, room.swaps.isEmpty, room.buffered.isEmpty,
                room.previewRisk(replacing: nil, pendingInput: false) == nil
            {
                let action: InputEvent
                if mistake && room.tick >= stage.lastWaveTick {
                    mistake = false
                    let who = stage.cast[rng.next(stage.cast.count)]
                    let choices = room.graph.ids.filter { room.canMove(who, to: $0) }
                    guard !choices.isEmpty else { throw Validation.input }
                    action = .drop(who, choices[rng.next(choices.count)])
                } else {
                    guard let move = Solver.path(room, depth: 3)?.first else { throw Validation.input }
                    if let other = move.displaced, rng.next(2) == 0 {
                        action = .drop(other, move.from)
                    } else {
                        action = .drop(move.mover, move.to)
                    }
                }
                commands.append(Command(tick: room.tick + 1, event: action))
                inputs = [action]
                next = room.tick + Ride.hz + rng.next(2 * Ride.hz)
            }
            room.advance(inputs)
            progress.observe(room)
            if room.disruption {
                waves += 1
                next = room.tick + Ride.hz + rng.next(Ride.hz)
            }
            if room.disruption || !room.lastCommits.isEmpty {
                guard room.violations().isEmpty else { throw Validation.input }
            }
        }
        guard !room.ended, RideRules.allContent(room), waves == stage.timeline.count - 1,
            !mistake, commands.count == room.metrics.committed
        else { throw Validation.timing }
        let trace = Replay(
            stage: stage, seed: seed, tuning: room.tuning, commitGuard: room.commitGuard, inputs: commands,
            ticks: room.tick)
        let check = try trace.reconstructed(stage: stage) { _ in }
        guard check.hash == room.hash else { throw Validation.input }
        return check.hash
    }
}
