public enum Family { case smell, noise, view, proximity }
public enum Preference: Equatable {
    case near(Species), avoid(Species), alone, freshAir, bakery, quiet, company, window, sightline
    case openView, scenery(Scenery), clearSightline, likesNoise, sheltered, faceTravel, nearGroup
    public var family: Family {
        switch self {
        case .near, .avoid, .alone, .company, .nearGroup, .faceTravel: return .proximity
        case .freshAir, .bakery, .sheltered: return .smell
        case .quiet, .likesNoise: return .noise
        case .window, .sightline, .scenery, .openView, .clearSightline: return .view
        }
    }
}
public struct Rule {
    public let preference: Preference
    public let need: Bool
    init(_ kind: Preference, _ need: Bool = false) { preference = kind; self.need = need }
}
extension Rule {
    init(token: String) throws {
        let need = token.hasSuffix("!")
        let text = need ? String(token.dropLast()) : token
        let kind: Preference
        switch text {
        case "window": kind = .window
        case "freshAir": kind = .freshAir
        case "bakery": kind = .bakery
        case "sightline": kind = .sightline
        case "alone": kind = .alone
        case "parent": kind = .near(.parentDuck)
        case "child": kind = .near(.duckling)
        case "near(dog)": kind = .near(.dog)
        case "company": kind = .company
        case "quiet": kind = .quiet
        case "sheltered": kind = .sheltered
        case "likesNoise": kind = .likesNoise
        case "faceTravel": kind = .faceTravel
        case "openView": kind = .openView
        case "clearSightline": kind = .clearSightline
        case "nearGroup": kind = .nearGroup
        case let text where text.hasPrefix("avoid(") && text.hasSuffix(")"):
            let target = String(text.dropFirst(6).dropLast())
            guard let other = Species.allCases.first(where: { String(describing: $0) == target }) else {
                throw StageError.invalidRule
            }
            kind = .avoid(other)
        default:
            guard let value = Scenery(rawValue: text) else { throw StageError.invalidRule }
            kind = .scenery(value)
        }
        self.init(kind, need)
    }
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
        let seat = graph[p]
        func adjacent(_ other: Species) -> Bool {
            Adjacency.neighbours(of: p, in: graph).contains { seating.occupant($0.seat) == other }
        }
        func hasCompany() -> Bool {
            Adjacency.neighbours(of: p, in: graph).contains { seating.occupant($0.seat) != nil }
        }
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
            return !Adjacency.earshot(of: p, in: graph).contains(q)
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
    public func rules(_ who: Species) -> [Rule] { stage.profiles[who.rawValue] }
    public func concern(_ who: Species) -> Preference? {
        rules(who).first(where: { !satisfied($0.preference, for: who) })?.preference
    }
    public func satisfaction(_ who: Species) -> UInt16 { feelings[who.rawValue] }
    mutating func evaluateRoom() {
        var sum = 0, count = 0, comfortable = 0, needs = true
        for rider in Species.allCases {
            var value = 0
            if seating.seat(of: rider) != nil {
                count += 1
                var weight = 0, earned = 0
                for rule in rules(rider) {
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
        happy = count > 0 && comfortable * 100 >= count * stage.target && needs
    }
}
