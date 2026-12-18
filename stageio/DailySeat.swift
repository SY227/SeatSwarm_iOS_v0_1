import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

/// A receipt can change access, never the player's progress or preferences.
public enum EntitlementEvent: CaseIterable, Equatable, Sendable {
    case verified, revoked, empty, unverified, failed, cancelled, pending
}

public enum Entitlement: CaseIterable, Equatable, Sendable {
    case free, fullJourney, preview, arcade

    public var grantsAccess: Bool { self != .free }
    public var showsStore: Bool { self == .free || self == .fullJourney }

    /// Only a verified revocation can clear ownership. A refresh can return
    /// an empty sequence even when a previously verified transaction is valid.
    public func applying(_ event: EntitlementEvent) -> Entitlement {
        guard showsStore else { return self }
        switch event {
        case .verified: return .fullJourney
        case .revoked: return .free
        case .empty: return self
        case .unverified, .failed, .cancelled, .pending: return self
        }
    }
}

/// A single switch controls visibility. Reject unknown keys so that a remote-style offer,
/// paid timer or notification prompt cannot silently enter the schema.
public struct EngagementPolicy: Codable, Equatable {
    public let dailySeat: Bool
    public init(dailySeat: Bool = true) { self.dailySeat = dailySeat }
    public init(from decoder: Decoder) throws {
        let config = try decoder.singleValueContainer().decode([String: Bool].self)
        guard config.count == 1, let enabled = config["dailySeat"] else { throw Validation.input }
        dailySeat = enabled
    }
    /// A purchase card belongs only at the boundary before a locked campaign room.
    public static func requiresPass(
        for id: Int, daily: Bool, tour: Bool, storyFlow: Bool, entitlement: Entitlement,
        inRoom: Bool
    ) -> Bool {
        !inRoom && !daily && !tour && storyFlow && !entitlement.grantsAccess && id > 8
    }
    public func offers(day: Int, today: Int) -> Bool { dailySeat && day >= 0 && day <= today }
}

/// Each family teaches one constraint on top of a shared cast and view.
public enum DailyFamily: String, CaseIterable, Codable {
    case views, space, quiet, partners

    public var name: String {
        switch self {
        case .views: return "Changing views"
        case .space: return "Room to breathe"
        case .quiet: return "Quiet corner"
        case .partners: return "Side by side"
        }
    }

    public var clue: String {
        switch self {
        case .views: return "Seat both sightseers facing the view."
        case .space: return "Seat the marked pair apart."
        case .quiet: return "Seat quiet riders far from Parrot."
        case .partners: return "Seat Duckling and Mum together by the view."
        }
    }

    public func teaches(_ rule: Preference) -> Bool {
        switch (self, rule) {
        case (.views, .openView), (.space, .avoid), (.quiet, .quiet), (.partners, .near): return true
        default: return false
        }
    }
}

public struct ValidatedStage {
    public let date: Int
    public var theme: WeeklyTheme? { WeeklyTheme.theme(date: date) }
    public let family: DailyFamily
    public let stage: StageDefinition
    public let solution: [Command]
    fileprivate init(_ stage: StageDefinition, _ solution: [Command], family: DailyFamily, date: Int) {
        self.date = date
        self.family = family
        self.stage = stage
        self.solution = solution
    }
}

/// Read the six authored geometries once. Generation itself has no I/O, clock,
/// entitlement, account or preference inputs. A UTC day selects a card, four
/// additional guest requests and three to six changes of view.
public struct DailySeat {
    private let templates: [Venue: [String: Any]]
    private let links: [Venue: [[Int]]]
    private let deck: [DailyDeal]

    public static func family(date: Int) -> DailyFamily {
        let families = DailyFamily.allCases
        return families[max(0, date) % families.count]
    }

    public init() throws {
        #if os(iOS)
            guard let base = Bundle.main.resourceURL else { throw StageError.malformed }
        #else
            let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        #endif
        var sources = [Venue: [String: Any]]()
        var neighbourIndices = [Venue: [[Int]]]()
        for venue in Venue.allCases {
            let folder = base.appendingPathComponent("content/stages").appendingPathComponent(venue.rawValue)
            let files = try FileManager.default.contentsOfDirectory(
                at: folder, includingPropertiesForKeys: nil)
            guard
                let file = files.filter({ $0.pathExtension == "json" }).sorted(by: {
                    $0.lastPathComponent < $1.lastPathComponent
                }).first
            else { throw StageError.malformed }
            let bytes = try Data(contentsOf: file)
            let source = try StageCatalog.decode(bytes)
            guard let object = try JSONSerialization.jsonObject(with: bytes) as? [String: Any] else {
                throw StageError.malformed
            }
            sources[venue] = object
            neighbourIndices[venue] = source.graph.ids.map { Adjacency.indices(of: $0, in: source.graph) }
        }
        templates = sources
        links = neighbourIndices
        deck = DailyDeal.cards
    }

    private func card(date: Int) throws -> DailyDeal {
        guard (0...1_000_000).contains(date), !deck.isEmpty else { throw StageError.identity }
        let deal = deck[date % deck.count]
        return deal
    }

    /// The date selects exactly one authored geometry, independent of the
    /// series of wishes assigned to that day's deck entry.
    public func venue(date: Int) throws -> Venue {
        try card(date: date).venue
    }

    /// Both sightseers must change sides after every scenery
    /// change. A move cannot put both on the opposite side at once. The two
    /// exchanges prove par. Odd pars start with one already on the correct side.
    public func generate(date: Int) throws -> ValidatedStage {
        let deal = try card(date: date)
        let series = date / deck.count
        guard var file = templates[deal.venue], let neighbourIndices = links[deal.venue] else {
            throw StageError.malformed
        }
        var requests = deal.wishes(neighbourIndices: neighbourIndices, series: series)
        var initial = Array<Any>(repeating: NSNull(), count: neighbourIndices.count)
        let par = 6 + date % 7
        let legs = (par + 1) / 2
        let odd = !par.isMultiple(of: 2)
        var seats = deal.seats
        if odd { seats.swapAt(deal.swaps[1].0, deal.swaps[1].1) }
        for (rider, seat) in seats.enumerated() { initial[seat] = rider }
        let seconds = 120
        let interval = seconds * Ride.hz / legs
        let views: [Scenery] = [.nature, .water, .street, .landmark]
        let timeline = (0..<legs).map { i -> [String: Any] in
            [
                "at": i * interval,
                "scenery": views[(i + date + series) % views.count].rawValue,
                "side": i.isMultiple(of: 2) ? "left" : "right", "light": 86,
                "cue": "landmark",
            ]
        }
        file["id"] = 1000 + date % 3000
        file["title"] = deal.family.name
        file["roles"] = Array(repeating: "", count: seats.count)
        file["storyBeat"] = deal.family.clue
        file["lesson"] = "combine"
        file["tutorial"] = false
        file["duration"] = seconds * Ride.hz
        file["target"] = 100
        file["initial"] = initial
        file["cast"] = Species.allCases.map(\.rawValue)
        file["events"] = [Int]()
        file["timeline"] = timeline
        file["rules"] = deal.primary.map { rules in
            rules.split(separator: ",").map { String($0) + "!" }
        }
        file["today"] = requests
        file["lanterns"] = ["silver": 75, "gold": 80, "moves": par]
        var stage = try StageCatalog.decode(JSONSerialization.data(withJSONObject: file))
        if let theme = WeeklyTheme.theme(date: date) {
            let guest = try theme.guest(in: stage, swaps: deal.swaps, date: date)
            requests[guest.rawValue].append(theme.rawValue + "!")
            file["today"] = requests
            stage = try StageCatalog.decode(JSONSerialization.data(withJSONObject: file))
        }
        var room = State(stage: stage)
        guard Solver.path(room, depth: 2)?.count == (odd ? 1 : 2) else { throw Validation.input }
        var log = [Command]()
        for segment in stage.timeline {
            while room.tick < segment.at { room.advance() }
            guard !room.happy else { throw Validation.input }
            let count = odd && segment.at == 0 ? 1 : 2
            for pair in deal.swaps.prefix(count) {
                guard let mover = Species(rawValue: pair.0), let partner = Species(rawValue: pair.1),
                    let seat = room.seating.seat(of: partner)
                else { throw Validation.input }
                let event = InputEvent.drop(mover, seat)
                log.append(Command(tick: room.tick + 1, event: event))
                room.advance([event])
                for _ in 0..<room.tuning.animTicks { room.advance() }
            }
            guard room.happy, room.metrics.committed == log.count else { throw Validation.input }
        }
        guard log.count == par else { throw Validation.input }
        return ValidatedStage(stage, log, family: deal.family, date: date)
    }
}

struct DailyDeal {
    let family: DailyFamily
    let venue: Venue
    let seats: [Int]
    let primary: [String]
    let swaps: [(Int, Int)]
    init(_ family: DailyFamily, _ venue: Venue, _ seats: [Int], _ rules: String, _ pairs: [(Int, Int)]) {
        self.family = family
        self.venue = venue
        self.seats = seats
        primary = rules.split(separator: " ").map(String.init)
        swaps = pairs
    }

    /// Avoid requests must be compatible with both arrangements and both
    /// intermediate positions. Rank the widest choice sets first, tie by cast.
    /// The four mixed-radix digits span at least 64 weeks of deck rotations.
    func wishes(neighbourIndices: [[Int]], series: Int) -> [[String]] {
        var options = seats.indices.map { Set(seats.indices).subtracting([$0]) }
        for mask in 0..<4 {
            var placed = seats
            for (i, pair) in swaps.enumerated() where mask & (1 << i) != 0 {
                placed.swapAt(pair.0, pair.1)
            }
            for i in seats.indices {
                for j in seats.indices where neighbourIndices[placed[i]].contains(placed[j]) {
                    options[i].remove(j)
                }
            }
        }
        let riders = seats.indices.filter { $0 != swaps[0].0 && $0 != swaps[1].0 }.sorted { a, b in
            options[a].count == options[b].count ? a < b : options[a].count > options[b].count
        }
        var result = Array(repeating: [String](), count: seats.count)
        var code = series * 11 + seats[0]
        for i in riders.prefix(4) {
            let choices = options[i].sorted()
            let target = Species.allCases[choices[code % choices.count]]
            result[i] = ["avoid(\(target))!"]
            code /= choices.count
        }
        return result
    }
}
