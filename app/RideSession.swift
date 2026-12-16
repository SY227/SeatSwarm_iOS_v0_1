import Foundation

/// Sole owner of the evolving room. SpriteKit receives snapshots and emits commands.
final class RideSession {
    private(set) var state = State()
    func start(_ stage: StageDefinition, seed: UInt64, tuning: Tuning, guarded: Bool, systemic: Bool) {
        state = State(
            stage: stage, seed: seed, tuning: tuning, commitGuard: guarded, exteriorSystemic: systemic)
    }
    func dispatch(_ events: [InputEvent]) { state.advance(events) }
    func trace(_ log: [Command]) -> Replay {
        if state.stage.id == 0 {
            return Replay(
                seed: state.seed, tuning: state.tuning, commitGuard: state.commitGuard, inputs: log,
                ticks: state.tick)
        }
        return Replay(
            stage: state.stage, seed: state.seed, tuning: state.tuning, commitGuard: state.commitGuard,
            inputs: log, ticks: state.tick, exteriorSystemic: state.exteriorSystemic)
    }
}
