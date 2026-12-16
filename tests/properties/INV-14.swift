import XCTest

@testable import SeatCore

final class LocalityTests: XCTestCase {
    func testOutsideRadiusDoesNotAffectSatisfaction() {
        var base = State(commitGuard: false)
        var checked: Set<Species> = []
        for when in [0] + Ride.events.map(\.at) {
            base.waitTicks(when - base.tick)
            for mover in animals {
                guard let source = base.seating.seat(of: mover) else { continue }
                for to in base.graph.ids {
                    guard let result = base.projected(mover, to: to) else { continue }
                    for observer in animals {
                        guard let origin = base.seating.seat(of: observer) else { continue }
                        if !Audit.inRadius(source, observer, origin, base)
                            && !Audit.inRadius(to, observer, origin, base)
                        {
                            XCTAssertEqual(base.satisfaction(observer), result.satisfaction(observer))
                            checked.insert(observer)
                        }
                    }
                }
            }
        }
        XCTAssertEqual(checked, Set(animals))
    }
}

extension Audit {
    static func inRadius(_ position: SeatID, _ observer: Species, _ origin: SeatID, _ state: State) -> Bool {
        let graph = state.graph
        if position == origin { return true }
        let local = Reference.contacts(graph, origin)
        if local.contains(position.raw) { return true }
        for rule in state.rules(observer) {
            switch rule.preference {
            case .sightline, .clearSightline:
                if graph[origin].front == position.raw { return true }
            case .quiet:
                if local.contains(where: { Reference.contacts(graph, SeatID($0)).contains(position.raw) }) {
                    return true
                }
            case .nearGroup:
                if graph[origin].group == graph[position].group { return true }
            default: break
            }
        }
        return false
    }
}
