public enum Family { case smell, noise, view, proximity }
public enum Preference: Equatable {
    case near(Species), alone, freshAir, quiet, company, window, sightline
    public var family: Family {
        switch self {
        case .near, .alone, .company: return .proximity
        case .freshAir: return .smell
        case .quiet: return .noise
        case .window, .sightline: return .view
        }
    }
}
public struct Rule {
    public let preference: Preference
    public let need: Bool
    init(_ kind: Preference, _ need: Bool = false) { preference = kind; self.need = need }
}
extension Species {
    static let profiles: [[Rule]] = [
        [Rule(.window, true), Rule(.freshAir), Rule(.sightline)],
        [Rule(.quiet, true)], [Rule(.company)], [Rule(.company)],
        [Rule(.alone, true)], [Rule(.near(.parentDuck), true)],
        [Rule(.near(.duckling), true)], [Rule(.company)],
    ]
    public var rules: [Rule] { Self.profiles[rawValue] }
}
extension State {
    public var litWindow: Int? {
        guard seating.seat(of: .dog) != nil && seating.seat(of: .skunk) != nil else { return nil }
        return sun
    }
    public func satisfied(_ preference: Preference, for who: Species) -> Bool {
        guard let p = seating.seat(of: who) else { return false }
        let left = p.column > 0 ? seating.occupant(SeatID(p.raw - 1)) : nil
        let right = p.column < 4 ? seating.occupant(SeatID(p.raw + 1)) : nil
        switch preference {
        case .near(let other): return left == other || right == other
        case .alone: return left == nil && right == nil
        case .freshAir: return left != .skunk && right != .skunk
        case .quiet:
            if noisyRow == p.row { return false }
            guard let q = seating.seat(of: .parrot) else { return true }
            return q.row != p.row || abs(q.column - p.column) > 2
        case .company: return left != nil || right != nil
        case .window:
            // Under a stop's canopy the light is diffuse at both windows.
            if let lit = litWindow { return p.column == lit }
            return p.column == 0 || p.column == 4
        case .sightline: return p.row == 0 || seating.occupant(SeatID(p.raw - 5)) != .dog
        }
    }
    public func concern(_ who: Species) -> Preference? {
        who.rules.first(where: { !satisfied($0.preference, for: who) })?.preference
    }
    public func satisfaction(_ who: Species) -> UInt16 { feelings[who.rawValue] }
    mutating func evaluateRoom() {
        var sum = 0, count = 0, comfortable = 0, needs = true
        for rider in Species.allCases {
            var value = 0
            if seating.seat(of: rider) != nil {
                count += 1
                var weight = 0, earned = 0
                for rule in rider.rules {
                    let units = rule.need ? 2 : 1
                    weight += units
                    if satisfied(rule.preference, for: rider) {
                        earned += units
                    } else if rule.need {
                        needs = false
                    }
                }
                value = earned * Self.fullScore / max(1, weight)
                if value >= Ride.content { comfortable += 1 }
            }
            feelings[rider.rawValue] = UInt16(value)
            sum += value
        }
        score = sum
        happy = count > 0 && comfortable * 100 >= count * Ride.happyPercent && needs
    }
}
