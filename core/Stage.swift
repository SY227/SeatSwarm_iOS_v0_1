public enum Venue: String, Codable, CaseIterable { case bus, cafe, theater, wedding, ferry, concert }
public enum Side: String, Codable { case left, right, front, both, none }
public enum Scenery: String, Codable { case landmark, nature, water, street, tunnel, wall, screen, stage }

public enum WorldCue: String, Codable, CaseIterable {
    case landmark, tunnel, glare, band, construction, horn, bakery, fishmarket, flowers

    public var family: Family {
        switch self {
        case .landmark, .tunnel, .glare: return .view
        case .band, .construction, .horn: return .noise
        case .bakery, .fishmarket, .flowers: return .smell
        }
    }
}

extension State {
    /// A stop and scenery can share a tick. Give the stop priority while
    /// both are pending. This read-only forecast never advances the clock.
    public var upcomingCue: WorldCue? {
        if stage.isTutorial {
            let start = 2 * Ride.hz
            if tick >= start && tick < start + Ride.telegraphTicks { return exterior.cue }
        }
        if warning != nil, stage.events.indices.contains(cursor), let cue = stage.events[cursor].cue {
            return cue
        }
        return upcoming?.cue
    }
}

public struct Segment: Codable, Equatable {
    private let signal: WorldCue?
    private enum CodingKeys: String, CodingKey {
        case at, scenery, side, light
        case signal = "cue"
    }
    public var cue: WorldCue { signal ?? (scenery == .tunnel ? .tunnel : .landmark) }

    public init(at: Int, scenery: Scenery, side: Side, light: Int, cue: WorldCue? = nil) {
        self.at = at
        self.scenery = scenery
        self.side = side
        self.light = light
        signal = cue
    }

    public let at: Int, scenery: Scenery, side: Side, light: Int
    public func visible(from seat: Side) -> Bool {
        if side == .front || side == .both { return seat != .none }
        return seat == .both || seat == side
    }
}
public enum StageError: Error, Equatable {
    case malformed, capacity, unknownSeat, links, partition, duplicate, unreachableWindow, invalidEvent,
        missingLead, cast, invalidRule, identity, invalidPlacement
}

public struct Cushion: Decodable, Equatable {
    public let x: Int, y: Int, row: Int, column: Int, group: Int
    public let side: Side, neighbors: [Int], front: Int?, across: Int?, tags: [String]
}

public struct SeatGraph: Decodable, Equatable {
    public let venueLayout: VenueLayout
    public let layout: FloorPlan?
    public let seats: [Cushion], ids: [SeatID]
    let contacts: [[Int]], chatter: [[Int]]
    let adjacency: Adjacency
    public var count: Int { seats.count }
    public func contains(_ seat: SeatID) -> Bool { seats.indices.contains(seat.raw) }
    public subscript(_ seat: SeatID) -> Cushion { seats[seat.raw] }
    public func links(_ seat: SeatID) -> [Int] { contacts[seat.raw] }
    public func audible(_ seat: SeatID) -> [Int] { chatter[seat.raw] }
    enum Keys: String, CodingKey { case seats, layout }
    public init(from decoder: Decoder) throws {
        let raw = try decoder.container(keyedBy: Keys.self)
        try self.init(
            seats: raw.decode([Cushion].self, forKey: .seats),
            layout: raw.decodeIfPresent(FloorPlan.self, forKey: .layout))
    }
    public init(seats: [Cushion], layout plan: FloorPlan? = nil) throws {
        if let plan, !(195...4096).contains(plan.height) { throw StageError.invalidPlacement }
        self.layout = plan
        guard (2...16).contains(seats.count) else { throw StageError.capacity }
        var contactList = [[Int]](), coords = Set<Int>(), layout = Set<Int>()
        for (i, seat) in seats.enumerated() {
            guard (0..<16).contains(seat.group), (0..<16).contains(seat.row), (0..<16).contains(seat.column),
                layout.insert(seat.row * 16 + seat.column).inserted
            else { throw StageError.partition }
            guard (85...1764).contains(seat.x), (195...(plan?.height ?? 796)).contains(seat.y),
                coords.insert(seat.x * 8192 + seat.y).inserted
            else { throw StageError.invalidPlacement }
            guard
                seat.tags.contains("window")
                    == (seat.side == .left || seat.side == .right || seat.side == .both),
                plan != nil || seat.side != .left || seat.x < 925,
                plan != nil || seat.side != .right || seat.x > 925,
                seat.side != .front || seat.tags.contains("screen") || seat.tags.contains("stage")
            else { throw StageError.unreachableWindow }
            guard Set(seat.neighbors).count == seat.neighbors.count else { throw StageError.links }
            for index in seat.neighbors + [seat.front, seat.across].compactMap({ $0 }) {
                guard seats.indices.contains(index), index != i else { throw StageError.unknownSeat }
            }
            for index in seat.neighbors {
                guard seats[index].neighbors.contains(i), seats[index].group == seat.group else {
                    throw StageError.links
                }
            }
            if let front = seat.front, seats[front].row >= seat.row { throw StageError.links }
            var links = seat.neighbors
            if let pair = seat.across {
                guard seats[pair].across == i else { throw StageError.links }
                if !links.contains(pair) { links.append(pair) }
            }
            contactList.append(links)
        }
        guard seats.contains(where: { $0.side != .none }) else { throw StageError.unreachableWindow }
        if let plan, try plan.derive(seats) != seats { throw StageError.links }
        self.seats = seats
        let inventory = VenueLayout(seats, plan: plan)
        venueLayout = inventory
        ids = inventory.slots.map(\.id)
        contacts = contactList
        let twoHops = seats.indices.map { i in
            Set(contactList[i] + contactList[i].flatMap { contactList[$0] }).subtracting([i]).sorted()
        }
        chatter = twoHops
        adjacency = Adjacency(
            seats: seats, travel: plan?.travel ?? false, links: contactList, audible: twoHops)
    }
    static let classic: SeatGraph = {
        let width = Ride.columns
        return try! SeatGraph(
            seats: Ride.points.indices.map { i in
                let row = i / width, col = i % width
                let side: Side = col == 0 ? .left : (col == width - 1 ? .right : .none)
                let links = [i - 1, i + 1].filter { Ride.points.indices.contains($0) && $0 / width == row }
                return Cushion(
                    x: Ride.points[i][0], y: Ride.points[i][1], row: row, column: col, group: row, side: side,
                    neighbors: links, front: row == 0 ? nil : i - width, across: nil,
                    tags: side == .none ? [] : ["window"])
            })
    }()
}

public enum Lesson: String, Decodable {
    case teach, twist, combine, challenge, finale
}

public struct LanternTargets: Decodable {
    public let silver: Int, gold: Int, moves: Int
    // A Daily puzzle or an earlier recording may lack calibration data.
    public let bar: LanternBar?
    public let source: String?
    static let standard = LanternTargets(silver: 75, gold: 80, moves: 12, bar: nil, source: nil)
}

public struct StageDefinition: Decodable {
    public let remix: VenueRemix?
    public let lanterns: LanternTargets
    public let lesson: Lesson
    public let isTutorial: Bool
    public var lastWaveTick: Int {
        isTutorial ? 0 : max(timeline.last?.at ?? 0, events.last?.at ?? 0)
    }

    public let id: Int, venue: Venue, title: String, storyBeat: String, duration: Int, target: Int
    public let graph: SeatGraph, initial: [Species?], events: [Stop], timeline: [Segment], twists: [String],
        cast: [Species]
    public var layout: FloorPlan? { graph.layout }
    public var venueLayout: VenueLayout { graph.venueLayout }
    public let profiles: [[Rule]]
    public let today: [[Rule]]
    public let roles: [String]?
    public let fingerprint: UInt64
    public static let legacy = StageDefinition()
    private init() {
        remix = nil
        id = 0; venue = .bus; title = "Countryside"; storyBeat = "bus"; duration = Ride.duration
        target = Ride.happyPercent; graph = .classic; initial = Ride.initial; events = Ride.events
        timeline = [Segment(at: 0, scenery: .nature, side: .both, light: 82)]
        twists = []; cast = Species.allCases; profiles = Species.profiles
        today = Array(repeating: [], count: Species.allCases.count)
        roles = nil
        lanterns = .standard
        lesson = .teach
        isTutorial = false
        fingerprint = 0
    }
    private struct File: Decodable {
        let id: Int, venue: Venue, title: String, storyBeat: String, duration: Int, target: Int
        let graph: SeatGraph, initial: [Species?], events: [Stop], timeline: [Segment], twists: [String],
            cast: [Species]
        let rules: [[String]]
        let today: [[String]]?
        let roles: [String]?
        let lanterns: LanternTargets?
        let tutorial: Bool?
        let lesson: Lesson?
    }
    public init(from decoder: Decoder) throws {
        // A retired field must fail closed rather than silently changing a puzzle.
        remix = nil
        enum Removed: String, CodingKey { case reserved }
        let old = try decoder.container(keyedBy: Removed.self)
        guard !old.contains(.reserved) else { throw StageError.invalidPlacement }
        let f = try File(from: decoder)
        let targets = f.lanterns ?? .standard
        guard (6...100).contains(targets.gold), targets.silver == targets.gold - 5,
            (1...128).contains(targets.moves)
        else { throw StageError.invalidRule }
        if let bar = targets.bar {
            guard bar.gold.ticks > 0, bar.silver.ticks > bar.gold.ticks,
                bar.silver.ticks <= f.duration, targets.source?.hasPrefix("human-persona@") == true
            else { throw StageError.invalidRule }
        }
        lanterns = targets
        lesson = f.lesson ?? .teach
        isTutorial = f.tutorial ?? false
        let minimumSeconds = f.venue == .bus ? 30 : 120
        guard (1...4096).contains(f.id), !f.title.isEmpty, !f.storyBeat.isEmpty,
            (minimumSeconds * Ride.hz...310 * Ride.hz).contains(f.duration),
            (1...100).contains(f.target)
        else { throw StageError.identity }
        guard f.initial.count == f.graph.count
        else { throw StageError.unknownSeat }
        let onBoard = f.initial.compactMap { $0 }
        guard Set(onBoard).count == onBoard.count, Set(f.cast).count == f.cast.count
        else { throw StageError.duplicate }
        guard (6...Species.allCases.count).contains(f.cast.count), Set(f.cast) == Set(onBoard),
            f.initial.count > f.cast.count
        else { throw StageError.cast }
        guard f.rules.count == Species.allCases.count else { throw StageError.invalidRule }
        let extras = f.today ?? Array(repeating: [], count: Species.allCases.count)
        guard extras.count == f.rules.count, (f.roles?.count ?? f.rules.count) == f.rules.count else {
            throw StageError.invalidRule
        }
        roles = f.roles
        today = try extras.map { try $0.map(Rule.init(token:)) }
        let parsed = try zip(f.rules, extras).map { base, added -> [Rule] in
            let tokens = base + added
            guard (1...3).contains(tokens.count), Set(tokens).count == tokens.count else {
                throw StageError.invalidRule
            }
            return try tokens.map(Rule.init(token:))
        }
        for who in f.cast {
            for rule in parsed[who.rawValue] {
                if rule.preference == .bakery {
                    guard f.venue == .cafe, f.twists.contains("scent"),
                        f.graph.ids.contains(where: {
                            f.graph[$0].tags.contains("kitchen")
                        })
                    else { throw StageError.invalidRule }
                }
                if case .avoid(let other) = rule.preference, !f.cast.contains(other) || other == who {
                    throw StageError.cast
                }
                if case .near(let friend) = rule.preference, !f.cast.contains(friend) || friend == who {
                    throw StageError.cast
                }
            }
        }
        var missing: Species?
        var last = 0
        for stop in f.events {
            // Only a solver-verified Remix can introduce a system exchange.
            guard stop.change != .expressStop, stop.change != .rushCounter else {
                throw StageError.invalidEvent
            }
            guard stop.at > 0 && stop.at <= f.duration - Ride.maxLatencyTicks else {
                throw StageError.invalidEvent
            }
            guard stop.at - last >= Ride.perCharTicks else { throw StageError.missingLead }
            last = stop.at
            if stop.change.isTransit {
                guard let rider = stop.change.rider, f.cast.contains(rider) else { throw StageError.cast }
                if stop.change == .dogOff || stop.change == .skunkOff {
                    guard missing == nil else { throw StageError.invalidEvent }
                    missing = rider
                } else {
                    guard missing == rider else { throw StageError.invalidEvent }
                    missing = nil
                }
            }
        }
        // A short teaching ride can settle without a scenery interruption.
        let singleScene = f.venue == .bus && lesson == .teach && targets.moves == 2 && f.events.isEmpty
        guard missing == nil, f.timeline.first?.at == 0, singleScene || f.timeline.count > 1 else {
            throw StageError.invalidEvent
        }
        var previous = -Ride.perCharTicks
        for seg in f.timeline {
            guard (0...100).contains(seg.light), seg.side != .none, seg.at >= 0,
                seg.at <= f.duration - Ride.maxLatencyTicks
            else { throw StageError.invalidEvent }
            guard seg.at - previous >= Ride.perCharTicks else { throw StageError.missingLead }
            previous = seg.at
            guard
                f.graph.ids.contains(where: { id in
                    let side = f.graph[id].side
                    if seg.scenery == .tunnel || seg.scenery == .wall {
                        return side != .none && !seg.visible(from: side)
                    }
                    return seg.visible(from: side)
                })
            else { throw StageError.unreachableWindow }
        }
        let changes = Set(f.events.map(\.at) + f.timeline.map(\.at)).sorted()
        try targets.bar?.validate(changes: changes)
        for (a, b) in zip(changes, changes.dropFirst()) where b - a < Ride.perCharTicks {
            throw StageError.missingLead
        }
        id = f.id; venue = f.venue; title = f.title; storyBeat = f.storyBeat
        duration = f.duration
        target = f.target
        graph = f.graph; initial = f.initial; events = f.events; timeline = f.timeline; twists = f.twists;
        cast = f.cast; profiles = parsed
        var h: UInt64 = 14695981039346656037
        func mix(_ value: String) {
            for b in value.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
            h = (h ^ 255) &* 1099511628211
        }
        mix(String(id)); mix(venue.rawValue); mix(String(duration)); mix(String(target))
        for c in f.graph.seats {
            mix(
                "\(c.x),\(c.y),\(c.row),\(c.column),\(c.group),\(c.side.rawValue),\(c.front ?? -1),\(c.across ?? -1)"
            )
            for n in c.neighbors { mix("n\(n)") }; for t in c.tags { mix("t" + t) }
        }
        for rider in f.initial { mix("r\(rider?.rawValue ?? -1)") }
        for e in f.events { mix("e\(e.at),\(e.change.rawValue)") }
        for e in f.timeline { mix("s\(e.at),\(e.light)," + e.scenery.rawValue + e.side.rawValue) }
        for group in f.rules { mix(group.joined(separator: ",")) }
        if let additions = f.today { for group in additions { mix(group.joined(separator: ",")) } }
        if let key = CodingUserInfoKey(rawValue: "archivedSeatMask"),
            let mask = decoder.userInfo[key] as? [Int]
        {
            for id in mask { mix("b\(id)") }
        }
        for t in f.twists { mix("t" + t) }
        fingerprint = h
    }
}
