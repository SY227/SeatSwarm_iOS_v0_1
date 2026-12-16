import XCTest

@testable import SeatCore

extension Audit {
    static func advisoryMatchesChange(_ before: State, _ after: State) -> Bool {
        guard before.metrics.guardRejected == after.metrics.guardRejected,
            after.lastCommits.count == after.lastMoods.count
        else { return false }
        guard !after.disruption, after.lastCommits.count == 1, let move = after.lastCommits.first,
            after.metrics.undos == before.metrics.undos
        else { return true }
        let riders = [move.mover] + [move.displaced].compactMap { $0 }
        let worse =
            after.score < before.score || riders.contains { after.satisfaction($0) < before.satisfaction($0) }
        let mood: Mood = worse ? .worse : (after.score > before.score ? .better : .same)
        return after.lastMoods.first == mood
    }
}

final class GuardTests: XCTestCase {
    func testPreviewAndCommitAgreeWithBothPartsOfTheGuard() throws {
        var forbidden = 0
        var permitted = 0
        for seed: UInt64 in [0, 227, 19, .max] {
            let free = State(seed: seed, commitGuard: false)
            let protected = State(seed: seed)
            XCTAssertEqual(free.seating, protected.seating)
            for who in animals {
                for to in free.graph.ids {
                    guard let result = free.projected(who, to: to) else { continue }
                    let displaced = free.seating.occupant(to)
                    let movers = [who] + [displaced].compactMap { $0 }
                    let legal =
                        result.score >= free.score
                        && movers.allSatisfy { result.satisfaction($0) >= free.satisfaction($0) }
                    XCTAssertTrue(protected.canMove(who, to: to))
                    var trial = protected
                    trial.advance([.drop(who, to)])
                    trial.waitTicks(trial.tuning.animTicks)
                    XCTAssertEqual(trial.seating, result.seating)
                    XCTAssertEqual(trial.metrics.committed, 1)
                    XCTAssertEqual(trial.lastMoods == [.worse], !legal)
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
