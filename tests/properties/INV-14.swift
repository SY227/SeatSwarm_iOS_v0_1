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
                for to in seats {
                    guard let result = base.projected(mover, to: to) else { continue }
                    for observer in animals {
                        guard let origin = base.seating.seat(of: observer) else { continue }
                        if !Audit.inRadius(source, observer, origin) && !Audit.inRadius(to, observer, origin)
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
    static func inRadius(_ position: SeatID, _ observer: Species, _ origin: SeatID) -> Bool {
        if observer == .cat && position.raw == origin.raw - 5 { return true }
        let radius = observer == .owl ? 2 : 1
        return position.raw / 5 == origin.raw / 5 && abs(position.raw - origin.raw) <= radius
    }
}
