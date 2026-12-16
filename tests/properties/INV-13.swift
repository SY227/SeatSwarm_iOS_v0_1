import XCTest

@testable import SeatCore

extension Audit {
    static func matchesReference(_ state: State) -> Bool {
        let oracle = Reference(state)
        return state.moods == oracle.values && state.score == oracle.score
            && state.happy == oracle.happy
    }
}

final class EvaluationTests: XCTestCase {
    func testPureEvaluationAndProjection() throws {
        for flag in flags {
            var current = State(commitGuard: flag)
            for stop in Ride.events {
                current.waitTicks(stop.at - current.tick)
                let hash = current.hash
                for who in animals {
                    for target in current.graph.ids {
                        let projected = current.projected(who, to: target)
                        XCTAssertEqual(current.canMove(who, to: target), projected != nil)
                        if let trial = projected {
                            let repeated = try XCTUnwrap(current.projected(who, to: target))
                            XCTAssertEqual(trial.moods, repeated.moods)
                            XCTAssertEqual(trial.hash, repeated.hash)
                            XCTAssertTrue(Audit.matchesReference(trial))
                        }
                    }
                }
                XCTAssertEqual(hash, current.hash)
                XCTAssertTrue(Audit.matchesReference(current))
            }
        }
    }
}
