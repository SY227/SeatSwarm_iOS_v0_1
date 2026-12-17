#if SWIFT_PACKAGE
    import SeatCore
#endif

public enum Arc: String, Codable, CaseIterable {
    case regular, pair, firstTrip
}

public struct ArcBeat: Hashable, Codable {
    public let venue: Venue
    public let arc: Arc

    public init(_ venue: Venue, _ arc: Arc) {
        self.venue = venue
        self.arc = arc
    }

    public var riders: [Species] {
        switch arc {
        case .regular: return [.dog]
        case .pair: return [.bunny, .cat]
        case .firstTrip: return venue == .concert ? [.duckling, .dog] : [.duckling, .parentDuck]
        }
    }

    public var text: String {
        switch (venue, arc) {
        case (.bus, .regular): return "Dog knows every bend on this route."
        case (.cafe, .regular): return "Dog spots the bakery opening."
        case (.theater, .regular): return "Dog watches the last light fade."
        case (.wedding, .regular): return "Dog sees two familiar faces under the arch."
        case (.ferry, .regular): return "Dog counts lights along the pier."
        case (.concert, .regular): return "Dog’s collar shines like the whole town."
        case (.bus, .pair): return "Bunny catches Cat’s eye across the aisle."
        case (.cafe, .pair): return "Bunny and Cat share a small table."
        case (.theater, .pair): return "One blanket. Two pairs of paws."
        case (.wedding, .pair): return "Bunny and Cat say yes."
        case (.ferry, .pair): return "Newlyweds watch the harbour slip away."
        case (.concert, .pair): return "Their first dance lasts all evening."
        case (.bus, .firstTrip): return "Duckling nestles against Mum."
        case (.cafe, .firstTrip): return "Mum shares a crumb with Duckling."
        case (.theater, .firstTrip): return "Duckling stays for the scary part."
        case (.wedding, .firstTrip): return "Duckling carries the petals."
        case (.ferry, .firstTrip): return "Duckling takes the lead up the ramp."
        case (.concert, .firstTrip): return "Duckling joins Dog. Mum beams from two seats away."
        }
    }

    public var route: String {
        switch arc {
        case .regular: return "Seat a happy Dog at a window."
        case .pair:
            if venue == .bus { return "Seat Bunny and Cat across the bus aisle." }
            if venue == .cafe { return "Seat Bunny and Cat at the same table." }
            return "Seat Bunny and Cat together."
        case .firstTrip:
            if venue == .concert { return "Seat Duckling with Dog, two places from Mum." }
            return "Seat Duckling beside Mum."
        }
    }

    /// Check landed arrangements only. Optional wishes never alter room score.
    public func earned(in room: State) -> Bool {
        guard room.stage.venue == venue, (1...48).contains(room.stage.id),
            room.metrics.committed > 0, room.swaps.isEmpty
        else { return false }
        func happy(_ rider: Species) -> Bool {
            room.rules(rider).allSatisfy { !$0.need || room.satisfied($0.preference, for: rider) }
        }
        switch arc {
        case .regular:
            guard let seat = room.seating.seat(of: .dog) else { return false }
            return room.graph[seat].side != .none && happy(.dog)
        case .pair:
            guard let b = room.seating.seat(of: .bunny), let c = room.seating.seat(of: .cat),
                happy(.bunny), happy(.cat)
            else { return false }
            let bunny = room.graph[b], cat = room.graph[c]
            if venue == .bus { return (bunny.column < 2) != (cat.column < 2) }
            if venue == .cafe { return bunny.group == cat.group }
            return Adjacency.indices(of: b, in: room.graph).contains(c.raw)
        case .firstTrip:
            guard let chick = room.seating.seat(of: .duckling),
                let mum = room.seating.seat(of: .parentDuck), happy(.duckling), happy(.parentDuck)
            else { return false }
            if venue == .concert {
                let a = room.graph[chick], b = room.graph[mum]
                // The plan's row index overlooks the gap between benches.
                // Compare centre distance in actual seat widths, rounded to
                // the nearest whole seat. No floating point in predicates.
                guard let pitch = room.stage.layout?.pitch else { return false }
                let dx = a.x - b.x, dy = a.y - b.y
                let span = 4 * (dx * dx + dy * dy)
                let twoSeats = span >= 9 * pitch * pitch && span < 25 * pitch * pitch
                return twoSeats && room.satisfied(.near(.dog), for: .duckling)
            }
            return Adjacency.indices(of: chick, in: room.graph).contains(mum.raw)
        }
    }
}

public struct StoryBook: Codable {
    public private(set) var stamps = Set<ArcBeat>()
    public static let all = Venue.allCases.flatMap { venue in Arc.allCases.map { ArcBeat(venue, $0) } }
    public init() {}
    public func goals(in venue: Venue) -> [ArcBeat] { Self.all.filter { $0.venue == venue } }

    public mutating func collect(_ room: State) -> [ArcBeat] {
        var fresh = [ArcBeat]()
        for beat in goals(in: room.stage.venue) where !stamps.contains(beat) && beat.earned(in: room) {
            stamps.insert(beat)
            fresh.append(beat)
        }
        return fresh
    }

    public func epilogue(in venue: Venue) -> String? {
        guard goals(in: venue).allSatisfy({ stamps.contains($0) }) else { return nil }
        switch venue {
        case .bus: return "Every window carries a little light."
        case .cafe: return "A table for two stays warm."
        case .theater: return "Two paws reach for the same ticket."
        case .wedding: return "Two names now share one invitation."
        case .ferry: return "The wake draws a silver ribbon."
        case .concert: return "Duckling saves Mum a seat for tomorrow."
        }
    }
}

/// A visit changes one optional request. No new seating constraint is
/// introduced, so the ordinary stage replay is also a certificate here.
public struct StoryVisit {
    public let rider: Species
    public let returnTick: Int
    public let wish: Preference
    public let reboarding: Bool
    public var warningTick: Int { returnTick - Ride.telegraphTicks }
    public func warning(at tick: Int) -> Bool { (warningTick..<returnTick).contains(tick) }

    public init?(_ stage: StageDefinition, enabled: Bool = true) {
        guard enabled, (9...48).contains(stage.id), stage.timeline.count > 1 else { return nil }
        if let entry = stage.events.first(where: { $0.change == .dogOn || $0.change == .skunkOn }),
            let guest = entry.change.rider
        {
            rider = guest
            returnTick = entry.at
            reboarding = true
        } else {
            rider = stage.id.isMultiple(of: 2) ? .parrot : .owl
            returnTick = stage.timeline[1].at
            reboarding = false
        }
        let candidate = rider
        let known = stage.profiles[candidate.rawValue]
        // Every candidate is taught by the end of the bus. Keep the
        // declarative wish fresh even if the rider has a matching must.
        let optional: [Preference] = [.near(.duckling), .window, .company, .freshAir]
        let start = (stage.id + stage.id / 8) % optional.count
        for i in optional.indices {
            let proposed = optional[(start + i) % optional.count]
            if !known.contains(where: { $0.preference == proposed }) {
                wish = proposed
                return
            }
        }
        return nil
    }
}
