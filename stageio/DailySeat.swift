import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

/// There is one opt-in. Reject unknown keys so that a remote-style offer,
/// paid timer or notification prompt cannot silently enter the schema.
public struct EngagementPolicy: Codable, Equatable {
    public let dailySeat: Bool
    public init(dailySeat: Bool = false) { self.dailySeat = dailySeat }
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

public struct ValidatedStage {
    public let stage: StageDefinition
    public let solution: [Command]
    fileprivate init(_ stage: StageDefinition, _ solution: [Command]) {
        self.stage = stage
        self.solution = solution
    }
}

/// Read the six authored geometries once. Generation itself has no I/O, clock,
/// entitlement, account or preference inputs. A UTC day selects a card, three
/// additional guest requests and three to six changes of view.
public struct DailySeat {
    private let templates: [Venue: [String: Any]]
    private let links: [Venue: [[Int]]]
    private let deck: [DailyDeal]

    public init() throws {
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
        deck = DailyDeal.cards
    }

    /// Each of the two sightseers must change sides after every scenery
    /// change. A move cannot put both on the opposite side at once. The two
    /// legal exchanges below therefore prove the lower bound as well as par.
    public func generate(date: Int) throws -> ValidatedStage {
        guard (0...1_000_000).contains(date), !deck.isEmpty else { throw StageError.identity }
        let deal = deck[(date * 37) % deck.count]
        let series = date / deck.count
        guard var file = templates[deal.venue], let contacts = links[deal.venue] else {
            throw StageError.malformed
        }
        let requests = deal.wishes(contacts: contacts, series: series)
        var initial = Array<Any>(repeating: NSNull(), count: contacts.count)
        for (rider, seat) in deal.seats.enumerated() { initial[seat] = rider }
        let legs = 3 + ((date + series) % 4)
        let seconds = 120
        let interval = seconds * Ride.hz / legs
        let views: [Scenery] = [.nature, .water, .street, .landmark]
        let timeline = (0..<legs).map { i -> [String: Any] in
            [
                "at": i * interval, "scenery": views[(i + date + series) % views.count].rawValue,
                "side": i.isMultiple(of: 2) ? "left" : "right", "light": 86,
                "cue": "landmark",
            ]
        }
        file["id"] = 1000 + date % 3000
        file["title"] = "Daily Seat"
        file["storyBeat"] = "Follow the view as it changes sides."
        file["lesson"] = "combine"
        file["tutorial"] = false
        file["duration"] = seconds * Ride.hz
        file["target"] = 100
        file["initial"] = initial
        file["cast"] = Species.allCases.map(\.rawValue)
        file["events"] = [Int]()
        file["reserved"] = [Int]()
        file["timeline"] = timeline
        file["rules"] = deal.primary.map { [$0 + "!"] }
        file["today"] = requests
        file["lanterns"] = ["silver": 75, "gold": 80, "moves": legs * 2]
        let stage = try StageCatalog.decode(JSONSerialization.data(withJSONObject: file))
        var room = State(stage: stage)
        guard Solver.path(room, depth: 2)?.count == 2 else { throw Validation.input }
        var log = [Command]()
        for segment in stage.timeline {
            while room.tick < segment.at { room.advance() }
            guard !room.happy else { throw Validation.input }
            for pair in deal.swaps {
                guard let mover = Species(rawValue: pair.0), let partner = Species(rawValue: pair.1),
                    let seat = room.seating.seat(of: partner), room.canMove(mover, to: seat)
                else { throw Validation.input }
                let event = InputEvent.drop(mover, seat)
                log.append(Command(tick: room.tick + 1, event: event))
                room.advance([event])
                for _ in 0..<room.tuning.animTicks { room.advance() }
            }
            guard room.happy, room.metrics.committed == log.count else { throw Validation.input }
        }
        return ValidatedStage(stage, log)
    }
}

struct DailyDeal {
    let venue: Venue
    let seats: [Int]
    let primary: [String]
    let swaps: [(Int, Int)]
    init(_ venue: Venue, _ seats: [Int], _ rules: String, _ pairs: [(Int, Int)]) {
        self.venue = venue
        self.seats = seats
        primary = rules.split(separator: " ").map(String.init)
        swaps = pairs
    }

    /// Avoid requests must be compatible with both arrangements and both
    /// intermediate positions. Rank the widest choice sets first, tie by cast.
    /// The three mixed-radix digits span at least 64 weeks of deck rotations.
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
        let riders = seats.indices.filter { $0 != swaps[1].0 }.sorted { a, b in
            options[a].count == options[b].count ? a < b : options[a].count > options[b].count
        }
        var result = Array(repeating: [String](), count: seats.count)
        var code = series * 11 + seats[0]
        for i in riders.prefix(3) {
            let choices = options[i].sorted()
            let target = Species.allCases[choices[code % choices.count]]
            result[i] = ["avoid(\(target))!"]
            code /= choices.count
        }
        return result
    }
}
