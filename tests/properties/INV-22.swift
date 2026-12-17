import Foundation
import StageIO
import XCTest
@testable import SeatCore

final class SystemicViewTests: XCTestCase {
    /// Compare two variants of the exact same stage. Only scenery differs.
    /// Keep the seat graph, controls, seed, timing, stops and weather fixed.
    func testSceneryChangesOnlyWithSystemicView() throws {
        var verified = 0
        for file in try StageFixtures.files {
            let bytes = try Data(contentsOf: file)
            let stage = try StageCatalog.decode(bytes)
            let initial = State(stage: stage)
            var raw = try StageFixtures.object(bytes)
            // Edited fixtures no longer match the two frozen file digests.
            // Keep the declared clock boundary when varying only the scenery.
            if let clock = stage.lanterns.bar, case .event(let tick) = clock.gate {
                var targets = try XCTUnwrap(raw["lanterns"] as? [String: Any])
                var bar = try XCTUnwrap(targets["bar"] as? [String: Any])
                bar["gate"] = ["event": ["tick": tick]]
                targets["bar"] = bar
                raw["lanterns"] = targets
            }
            let phases = try XCTUnwrap(raw["timeline"] as? [[String: Any]])
            for animal in stage.cast {
                for rule in initial.rules(animal) {
                    let bright: Scenery, dark: Scenery
                    switch rule.preference {
                    case .openView: bright = .nature; dark = .tunnel
                    case .scenery(let desired): bright = desired; dark = desired == .nature ? .water : .nature
                    default: continue
                    }
                    let available = stage.graph.ids
                    let split =
                        available.contains { stage.graph[$0].side == .left }
                        && available.contains { stage.graph[$0].side == .right }
                    if dark == .tunnel && !split { continue }
                    let side: Side =
                        split
                        ? .left : (available.contains { stage.graph[$0].side == .front } ? .front : .both)
                    let target = try XCTUnwrap(
                        available.first { id in
                            split ? (stage.graph[id].side == .left) : (stage.graph[id].side != .none)
                        })
                    func atTarget(_ definition: StageDefinition, _ flag: Bool) throws -> State {
                        let world = State(stage: definition, commitGuard: false, exteriorSystemic: flag)
                        if world.seating.seat(of: animal) == target { return world }
                        return try XCTUnwrap(world.projected(animal, to: target))
                    }
                    func withScenery(_ scenery: Scenery) throws -> StageDefinition {
                        var timeline = phases
                        timeline[0]["scenery"] = scenery.rawValue
                        timeline[0]["side"] = side.rawValue
                        raw["timeline"] = timeline
                        return try StageCatalog.decode(StageFixtures.bytes(raw))
                    }
                    let brightStage = try withScenery(bright)
                    let darkStage = try withScenery(dark)
                    let a = try atTarget(brightStage, true)
                    let b = try atTarget(darkStage, true)
                    XCTAssertTrue(a.satisfied(rule.preference, for: animal))
                    XCTAssertFalse(b.satisfied(rule.preference, for: animal))
                    XCTAssertGreaterThan(a.satisfaction(animal), b.satisfaction(animal))
                    let control = try atTarget(brightStage, false)
                    let blocked = try atTarget(darkStage, false)
                    XCTAssertEqual(control.moods, blocked.moods)
                    XCTAssertEqual(control.happy, blocked.happy)
                    XCTAssertEqual(
                        control.satisfied(rule.preference, for: animal),
                        blocked.satisfied(rule.preference, for: animal))
                    verified += 1
                }
            }
        }
        XCTAssertGreaterThan(verified, 0)
    }

    func testViewRuleFollowsVisibleSegment() throws {
        var transitions = 0
        for stage in try StageCatalog.load() {
            var active = State(stage: stage)
            var off = State(stage: stage, exteriorSystemic: false)
            for phase in stage.timeline.dropFirst() {
                active.waitTicks(phase.at - active.tick - 1)
                off.waitTicks(phase.at - off.tick - 1)
                let before = active, priorOff = off
                active.advance()
                off.advance()
                guard active.exterior == phase else { return XCTFail("Late scenery at stage \(stage.id)") }
                for who in stage.cast {
                    guard let seat = active.seating.seat(of: who), before.seating.seat(of: who) == seat else {
                        continue
                    }
                    for rule in active.rules(who) {
                        let expected: Bool, original: Bool
                        switch rule.preference {
                        case .openView:
                            expected = Reference.openView(stage.graph[seat], during: phase)
                            original = Reference.openView(stage.graph[seat], during: before.exterior)
                        case .scenery(let desired):
                            expected =
                                phase.scenery == desired && Reference.exposed(stage.graph[seat], to: phase)
                            original =
                                before.exterior.scenery == desired
                                && Reference.exposed(stage.graph[seat], to: before.exterior)
                        default: continue
                        }
                        XCTAssertEqual(before.satisfied(rule.preference, for: who), original)
                        XCTAssertEqual(active.satisfied(rule.preference, for: who), expected)
                        XCTAssertEqual(
                            priorOff.satisfied(rule.preference, for: who),
                            off.satisfied(rule.preference, for: who))
                        if original != expected { transitions += 1 }
                    }
                }
            }
        }
        XCTAssertGreaterThan(transitions, 0)
        print("Observed \(transitions) active VIEW changes at shipped segment boundaries")
    }
}
