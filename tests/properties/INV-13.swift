import StageIO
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

extension EvaluationTests {
    /// Visit all unguarded one-move projections at every shipped boundary.
    /// This reaches reserved edges, side seats, paired tables, speaker zones
    /// and blocked views even when the optimal plan avoids those seats.
    func testAllStageRulesAgainstReference() throws {
        var checked = 0
        for stage in try StageCatalog.load() {
            for systemic in flags {
                var current = State(stage: stage, commitGuard: false, exteriorSystemic: systemic)
                for tick in StageFixtures.boundaries(stage) {
                    current.waitTicks(tick - current.tick)
                    guard Audit.matchesReference(current) else {
                        return XCTFail(
                            "Baseline differs at stage \(stage.id), tick \(tick), systemic=\(systemic)")
                    }
                    for rider in stage.cast {
                        let origin = current.seating.seat(of: rider)
                        for seat in stage.graph.ids {
                            let legal = origin != nil && origin != seat && !current.seating.locked(seat)
                            let trial = current.projected(rider, to: seat)
                            guard legal == (trial != nil) else {
                                return XCTFail("Move validation differs at stage \(stage.id), tick \(tick)")
                            }
                            guard let result = trial else { continue }
                            let oracle = Reference(result)
                            guard result.moods == oracle.values, result.happy == oracle.happy,
                                result.score == oracle.score
                            else {
                                return XCTFail(
                                    "Stage \(stage.id), tick \(tick), systemic=\(systemic), \(rider) to \(seat.raw). Expected \(oracle.values), got \(result.moods)."
                                )
                            }
                            checked += 1
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(checked, 0)
        print("Cross-checked \(checked) one-move projections independently")
    }
}
