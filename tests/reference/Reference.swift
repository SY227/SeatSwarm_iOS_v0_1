@testable import SeatCore

/// Slow oracle. Read the ordered graph, schedule and profiles. Never ask the
/// production evaluator for neighbors, satisfied flags, scores or mood.
struct Reference {
    let values: [UInt16]
    let score: Int
    let happy: Bool

    static func contacts(_ graph: SeatGraph, _ seat: SeatID) -> [Int] {
        var result = graph[seat].neighbors
        if let other = graph[seat].across, !result.contains(other) { result.append(other) }
        return result
    }

    static func exposed(_ seat: Cushion, to exterior: Segment) -> Bool {
        switch exterior.side {
        case .both, .front: return seat.side != .none
        default: return seat.side == exterior.side || seat.side == .both
        }
    }

    static func openView(_ seat: Cushion, during exterior: Segment) -> Bool {
        guard seat.side != .none else { return false }
        let appearsHere = exposed(seat, to: exterior)
        switch exterior.scenery {
        case .wall, .tunnel: return !appearsHere
        default: return appearsHere
        }
    }

    init(_ state: State) {
        let layout = state.occupants
        let stage = state.stage
        let graph = stage.graph
        var ratings = Array(repeating: UInt16(0), count: animals.count)
        var seated = 0
        var content = 0
        var needsMet = true
        for (i, occupant) in layout.enumerated() {
            guard let who = occupant else { continue }
            seated += 1
            let id = SeatID(i)
            let seat = graph[id]
            let neighbors = Self.contacts(graph, id)
            let company = neighbors.compactMap { layout[$0] }
            let front = seat.front.flatMap { layout[$0] }
            func respondsTo(_ rule: Preference) -> Bool {
                switch rule {
                case .near(let species): return company.contains(species)
                case .avoid(let species): return !company.contains(species)
                case .alone: return company.isEmpty
                case .company: return !company.isEmpty
                case .bakery:
                    return seat.tags.contains("kitchen") && stage.twists.contains("scent")
                case .freshAir:
                    return !company.contains(.skunk)
                        && !(stage.twists.contains("scent") && seat.tags.contains("kitchen"))
                case .quiet:
                    if state.noisyRow == seat.row { return false }
                    if stage.twists.contains("speakers") && seat.tags.contains("loud") { return false }
                    if company.contains(.parrot) { return false }
                    return !neighbors.contains { offset in
                        Self.contacts(graph, SeatID(offset)).contains { layout[$0] == .parrot }
                    }
                case .window:
                    let canopy = !layout.contains(.dog) || !layout.contains(.skunk)
                    let wanted = canopy ? nil : state.sun
                    switch seat.side {
                    case .left: return wanted == nil || wanted == 0
                    case .right: return wanted == nil || wanted != 0
                    case .both: return true
                    case .front: return stage.venue == .theater || stage.venue == .concert
                    case .none: return false
                    }
                case .sightline: return front != .dog
                case .clearSightline:
                    return !seat.tags.contains("pillar") && front != .dog
                        && !(stage.twists.contains("tall") && front == .parentDuck)
                case .openView:
                    return !state.exteriorSystemic || Self.openView(seat, during: state.exterior)
                case .scenery(let desired):
                    return !state.exteriorSystemic
                        || (state.exterior.scenery == desired
                            && Self.exposed(seat, to: state.exterior))
                case .sheltered: return !seat.tags.contains("draft")
                case .faceTravel: return !seat.tags.contains("reverse")
                case .likesNoise:
                    return state.noisyRow == seat.row || seat.tags.contains("loud")
                        || seat.tags.contains("dance")
                case .nearGroup:
                    return company.contains(.duckling) || company.contains(.parentDuck)
                }
            }
            var weights: [Bool] = []
            for rule in state.rules(who) {
                let met = respondsTo(rule.preference)
                weights.append(met)
                if rule.need {
                    weights.append(met)
                    if !met { needsMet = false }
                }
            }
            let credited = weights.filter { $0 }.count
            let raw = credited * Int(UInt16.max) / max(1, weights.count)
            ratings[who.rawValue] = UInt16(raw)
            if raw >= Ride.content { content += 1 }
        }
        values = ratings
        score = ratings.reduce(0) { $0 + Int($1) }
        happy = seated > 0 && needsMet && content * 100 >= seated * stage.target
    }
}
