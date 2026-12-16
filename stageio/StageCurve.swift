#if SWIFT_PACKAGE
    import SeatCore
#endif

/// INV-60. Bound authored moves before multiplying. Floor division is exact
/// for integer pars, including the +2 allowance at the tutorial exit.
public struct Par: Equatable {
    public let moves: Int

    public init?(_ moves: Int) {
        guard (1...128).contains(moves) else { return nil }
        self.moves = moves
    }

    public func permits(_ next: Par) -> Bool {
        next.moves <= max(moves + 2, moves * 3 / 2)
    }
}

public enum StageCurve {
    public static func validate(_ stage: StageDefinition, after previous: StageDefinition?) throws {
        guard let current = Par(stage.lanterns.moves) else { throw StageError.invalidRule }
        // A quarantined file must not cause a chain of false rejections.
        guard let previous = previous, previous.id + 1 == stage.id else { return }
        guard let prior = Par(previous.lanterns.moves), prior.permits(current) else {
            throw StageError.invalidRule
        }
        if previous.isTutorial {
            guard stage.duration >= 60 * Ride.hz else { throw StageError.invalidRule }
            let room = State(stage: stage)
            let unhappy = stage.cast.filter { rider in
                room.rules(rider).contains { $0.need && !room.satisfied($0.preference, for: rider) }
            }
            guard unhappy.count <= 2 else { throw StageError.invalidRule }
        }
    }
}
