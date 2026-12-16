import Foundation
import SeatCore

/// A RunSpec owns exactly one graph, set of rider profiles, exterior timeline,
/// tuning and guard. The solver freezes time. Within this isolated configuration,
/// all remaining inputs to projection are the seating, locked seats and active
/// environment. The seed affects the visual parallax offset, never the score.
private struct Position: Hashable {
    let seats: UInt64
    let locked: UInt16
    let phase: Int
    let sun, noise: Int?

    init(_ s: State) {
        seats = s.seating.key
        var mask: UInt16 = 0
        for seat in s.graph.ids where s.seating.locked(seat) { mask |= 1 << seat.raw }
        locked = mask
        phase = s.phase
        sun = s.sun
        noise = s.noisyRow
    }
}

/// Keep the expensive minimum-swap search single-flight without serializing
/// independent score probes. No cache stores a State, a gesture or a clock.
final class Plans: @unchecked Sendable {
    private let routeLock = NSLock()
    private var routes: [Position: [Move]] = [:]
    private let probeLock = NSLock()
    private var reached: [Position: Bool] = [:]
    private let choiceLock = NSLock()
    private var choices: [Position: [InputEvent]] = [:]

    func route(_ state: State) -> [Move] {
        let key = Position(state)
        routeLock.lock()
        defer { routeLock.unlock() }
        if let route = routes[key] { return route }
        let path = Solver.path(state, depth: 4) ?? []
        routes[key] = path
        return path
    }

    func improves(_ state: State) -> Bool {
        let key = Position(state)
        probeLock.lock()
        let answer = reached[key]
        probeLock.unlock()
        if let answer { return answer }
        let result = Solver.path(state, depth: 3, happy: false) != nil
        probeLock.lock()
        reached[key] = result
        probeLock.unlock()
        return result
    }

    func best(_ state: State, evaluate: () -> [InputEvent]) -> [InputEvent] {
        let key = Position(state)
        choiceLock.lock()
        defer { choiceLock.unlock() }
        if let actions = choices[key] { return actions }
        let actions = evaluate()
        choices[key] = actions
        return actions
    }
}
