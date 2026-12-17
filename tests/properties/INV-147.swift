import StageIO
import XCTest
@testable import SeatCore

/// Frozen State.satisfied from 7437b72. Deliberately reads the original
/// integer lists independently of the new typed adjacency projection.
extension State {
    fileprivate func buildSevenSatisfied(_ preference: Preference, for who: Species) -> Bool {
        guard let p = seating.seat(of: who) else { return false }
        let seat = graph[p]
        let neighbors = graph.links(p)
        func adjacent(_ who: Species) -> Bool { neighbors.contains { seating.occupant(SeatID($0)) == who } }
        func hasCompany() -> Bool { neighbors.contains { seating.occupant(SeatID($0)) != nil } }
        let front = seat.front.flatMap { seating.occupant(SeatID($0)) }
        switch preference {
        case .near(let other): return adjacent(other)
        case .avoid(let other): return !adjacent(other)
        case .nearGroup: return adjacent(.duckling) || adjacent(.parentDuck)
        case .alone: return !hasCompany()
        case .bakery: return stage.twists.contains("scent") && seat.tags.contains("kitchen")
        case .freshAir:
            return !adjacent(.skunk) && !(stage.twists.contains("scent") && seat.tags.contains("kitchen"))
        case .sheltered: return !seat.tags.contains("draft")
        case .faceTravel: return !seat.tags.contains("reverse")
        case .likesNoise:
            return seat.tags.contains("dance") || seat.tags.contains("loud") || noisyRow == seat.row
        case .quiet:
            if noisyRow == seat.row || (stage.twists.contains("speakers") && seat.tags.contains("loud")) {
                return false
            }
            guard let q = seating.seat(of: .parrot) else { return true }
            return !graph.audible(p).contains(q.raw)
        case .company: return hasCompany()
        case .window:
            guard seat.side != .none else { return false }
            if let lit = litWindow { return seat.side == (lit == 0 ? .left : .right) || seat.side == .both }
            return true
        case .sightline: return front != .dog
        case .clearSightline:
            return front != .dog && !(front == .parentDuck && stage.twists.contains("tall"))
                && !seat.tags.contains("pillar")
        case .openView:
            if !exteriorSystemic { return true }
            if exterior.scenery == .tunnel || exterior.scenery == .wall {
                return seat.side != .none && !exterior.visible(from: seat.side)
            }
            return exterior.visible(from: seat.side)
        case .scenery(let aim):
            return !exteriorSystemic || (exterior.scenery == aim && exterior.visible(from: seat.side))
        }
    }
}

final class EvaluationParityTests: XCTestCase {
    func testINV147EveryPreferenceOnRandomSeatings() throws {
        let stages = try StageCatalog.load()
        var rng = RNG(seed: 7437)
        var checked = 0
        for stage in stages {
            let ids = stage.graph.ids
            let initial = State(stage: stage)
            var room = initial
            for sample in 0..<10_000 {
                // Fisher-Yates over occupied and empty slots, preserving the inverse tables.
                var permutation = ids
                for end in ids.indices.dropFirst().reversed() {
                    permutation.swapAt(end, rng.next(end + 1))
                }
                let map = Dictionary(uniqueKeysWithValues: zip(ids, permutation))
                room.seating = try initial.seating.migrated(to: stage, map: map)
                room.sun = sample.isMultiple(of: 3) ? nil : rng.next(2)
                room.noisyRow = sample.isMultiple(of: 4) ? nil : stage.graph[ids[rng.next(ids.count)]].row
                for who in stage.cast {
                    let other = stage.cast[rng.next(stage.cast.count)]
                    let wishes: [Preference] = [
                        .near(other), .avoid(other), .alone, .freshAir, .bakery, .quiet, .company, .window,
                        .sightline, .openView, .scenery(room.exterior.scenery), .clearSightline, .likesNoise,
                        .sheltered, .faceTravel, .nearGroup,
                    ]
                    for rule in wishes + room.rules(who).map(\.preference) {
                        let baseline = room.buildSevenSatisfied(rule, for: who)
                        guard room.satisfied(rule, for: who) == baseline else {
                            return XCTFail("Stage \(stage.id), sample \(sample), \(who) differs for \(rule)")
                        }
                    }
                }
                checked += 1
            }
        }
        XCTAssertEqual(checked, 480_000)
        print("INV-147 Build 7 parity across \(checked) shuffled seatings and all sixteen preference kinds")
    }
}
