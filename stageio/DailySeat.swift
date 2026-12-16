import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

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
        for id: Int, daily: Bool, tour: Bool, storyFlow: Bool, unlocked: Bool, inRoom: Bool
    ) -> Bool {
        !inRoom && !daily && !tour && storyFlow && !unlocked && id > 8
    }
    public func offers(day: Int, today: Int) -> Bool { dailySeat && day >= 0 && day <= today }
}

/// Each family teaches one constraint on top of a shared cast and view.
public enum DailyFamily: String, CaseIterable, Codable {
    case views, space, quiet, partners, breeze, windows

    public var name: String {
        switch self {
        case .views: return "Changing views"
        case .space: return "Room to breathe"
        case .quiet: return "Quiet corner"
        case .partners: return "Side by side"
        case .breeze: return "Out of the breeze"
        case .windows: return "Sunlit windows"
        }
    }

    public var clue: String {
        switch self {
        case .views: return "Seat both sightseers facing the view."
        case .space: return "Seat the marked pair apart."
        case .quiet: return "Seat quiet riders far from Parrot."
        case .partners: return "Seat Duckling and Mum together by the view."
        case .breeze: return "Seat the sightseer away from drafts."
        case .windows: return "Seat both sightseers by sunny windows."
        }
    }

    public func teaches(_ rule: Preference) -> Bool {
        switch (self, rule) {
        case (.views, .openView), (.views, .scenery), (.space, .avoid), (.quiet, .quiet),
            (.partners, .near), (.breeze, .sheltered), (.windows, .window):
            return true
        default: return false
        }
    }
}

public struct ValidatedStage {
    public let family: DailyFamily
    public let stage: StageDefinition
    public let solution: [Command]
    fileprivate init(_ stage: StageDefinition, _ solution: [Command], family: DailyFamily) {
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

    public enum Model: CaseIterable { case four, six, composer }

    public static var defaultModel: Model {
        #if SW_H_B
            return .six
        #elseif SW_H_C
            return .composer
        #else
            return .four
        #endif
    }

    private let model: Model
    public static func family(date: Int, model: Model = DailySeat.defaultModel) -> DailyFamily {
        let families = DailyFamily.allCases
        return families[max(0, date) % (model == .four ? 4 : families.count)]
    }

    public func family(date: Int) -> DailyFamily { Self.family(date: date, model: model) }

    public init(model: Model = DailySeat.defaultModel) throws {
        self.model = model
        #if os(iOS)
            guard let base = Bundle.main.resourceURL else { throw StageError.malformed }
        #else
            let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        #endif
        var sources = [Venue: [String: Any]]()
        var contacts = [Venue: [[Int]]]()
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
            contacts[venue] = source.graph.ids.map { source.graph.links($0) }
        }
        templates = sources
        links = contacts
        deck = DailyDeal.cards.filter { model != .four || ![DailyFamily.breeze, .windows].contains($0.family) }
    }

    /// Both sightseers must change sides after every scenery
    /// change. A move cannot put both on the opposite side at once. The two
    /// exchanges prove par. Odd pars start with one already on the correct side.
    public func generate(date: Int) throws -> ValidatedStage {
        guard (0...1_000_000).contains(date), !deck.isEmpty else { throw StageError.identity }
        let deal = deck[date % deck.count]
        let series = date / deck.count
        guard var file = templates[deal.venue], let contacts = links[deal.venue] else {
            throw StageError.malformed
        }
        let requests = deal.wishes(contacts: contacts, series: series)
        var initial = Array<Any>(repeating: NSNull(), count: contacts.count)
        let par = 6 + date % 7
        let legs = (par + 1) / 2
        let odd = !par.isMultiple(of: 2)
        var seats = deal.seats
        if odd { seats.swapAt(deal.swaps[1].0, deal.swaps[1].1) }
        for (rider, seat) in seats.enumerated() { initial[seat] = rider }
        let seconds = 120
        let interval = seconds * Ride.hz / legs
        let views: [Scenery] = [.nature, .water, .street, .landmark]
        let scene = views[(date + series) % views.count]
        let timeline = (0..<legs).map { i -> [String: Any] in
            [
                "at": i * interval, "scenery": (model == .composer ? scene : views[(i + date + series) % views.count]).rawValue,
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
        if deal.family == .windows {
            file["events"] = (1..<legs).map { i in
                ["at": i * interval, "change": i.isMultiple(of: 2) ? 0 : 1]
            }
        }
        file["timeline"] = timeline
        file["rules"] = deal.primary.map { rules in
            rules.split(separator: ",").map { token in
                let kind = model == .composer && token == "openView" ? scene.rawValue : String(token)
                return kind + "!"
            }
        }
        file["today"] = requests
        file["lanterns"] = ["silver": 75, "gold": 80, "moves": par]
        let stage = try StageCatalog.decode(JSONSerialization.data(withJSONObject: file))
        var room = State(stage: stage)
        guard Solver.path(room, depth: 2)?.count == (odd ? 1 : 2) else { throw Validation.input }
        var log = [Command]()
        for segment in stage.timeline {
            while room.tick < segment.at { room.advance() }
            guard !room.happy else { throw Validation.input }
            let count = odd && segment.at == 0 ? 1 : 2
            let pairs: [(Int, Int)]
            // The composer chooses a particular type of scenery and
            // verifies the exact distance of each leg before returning
            // the paired route that keeps the next leg reachable.
            if model == .composer && Solver.path(room, depth: 2)?.count != count {
                throw Validation.input
            }
            do {
                pairs = deal.swaps.prefix(count).compactMap { pair in
                    guard let partner = Species(rawValue: pair.1), let seat = room.seating.seat(of: partner)
                    else { return nil }
                    return (pair.0, seat.raw)
                }
            }
            for pair in pairs {
                let seat = SeatID(pair.1)
                guard let mover = Species(rawValue: pair.0), room.graph.contains(seat)
                else { throw Validation.input }
                let event = InputEvent.drop(mover, seat)
                log.append(Command(tick: room.tick + 1, event: event))
                room.advance([event])
                for _ in 0..<room.tuning.animTicks { room.advance() }
            }
            guard room.happy, room.metrics.committed == log.count else { throw Validation.input }
        }
        guard log.count == par else { throw Validation.input }
        return ValidatedStage(stage, log, family: deal.family)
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
    func wishes(contacts: [[Int]], series: Int) -> [[String]] {
        var options = seats.indices.map { Set(seats.indices).subtracting([$0]) }
        for mask in 0..<4 {
            var placed = seats
            for (i, pair) in swaps.enumerated() where mask & (1 << i) != 0 {
                placed.swapAt(pair.0, pair.1)
            }
            for i in seats.indices {
                for j in seats.indices where contacts[placed[i]].contains(placed[j]) { options[i].remove(j) }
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
