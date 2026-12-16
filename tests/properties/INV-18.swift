import XCTest

@testable import SeatCore

extension Audit {
    static func commitGuardMonotone(_ before: State, _ after: State) -> Bool {
        guard after.commitGuard, !after.disruption, !after.lastCommits.isEmpty,
            after.metrics.undos == before.metrics.undos
        else { return true }
        if after.score < before.score { return false }
        if after.lastCommits.count == 1, let move = after.lastCommits.first {
            if after.satisfaction(move.mover) < before.satisfaction(move.mover) { return false }
            if let other = move.displaced, after.satisfaction(other) < before.satisfaction(other) {
                return false
            }
        }
        return true
    }
}

final class GuardTests: XCTestCase {
    func testPreviewAndCommitAgreeWithBothPartsOfTheGuard() throws {
        var forbidden = 0
        var permitted = 0
        for seed: UInt64 in [0, 227, 19, .max] {
            let free = State(seed: seed, commitGuard: false)
            let protected = State(seed: seed, commitGuard: true)
            XCTAssertEqual(free.seating, protected.seating)
            for who in animals {
                for to in free.graph.ids {
                    guard let result = free.projected(who, to: to) else { continue }
                    let displaced = free.seating.occupant(to)
                    let movers = [who] + [displaced].compactMap { $0 }
                    let legal =
                        result.score >= free.score
                        && movers.allSatisfy { result.satisfaction($0) >= free.satisfaction($0) }
                    XCTAssertEqual(protected.canMove(who, to: to), legal)
                    var trial = protected
                    trial.advance([.drop(who, to)])
                    trial.waitTicks(maxLatency)
                    XCTAssertEqual(trial.seating, legal ? result.seating : protected.seating)
                    XCTAssertEqual(trial.metrics.committed, legal ? 1 : 0)
                    if legal {
                        permitted += 1
                    } else {
                        var unguarded = free
                        unguarded.advance([.drop(who, to)])
                        unguarded.waitTicks(maxLatency)
                        XCTAssertEqual(unguarded.seating, result.seating)
                        forbidden += 1
                    }
                }
            }
        }
        XCTAssertGreaterThan(permitted, 0)
        XCTAssertGreaterThan(forbidden, 0)
    }
}
