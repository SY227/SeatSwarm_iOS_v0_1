#if SWIFT_PACKAGE
    import SeatCore
#endif

/// The switch belongs to the presentation layer. Neither the selection nor
/// a forecast can reach the input queue or become part of a replay.
public enum SignMode: String, Codable, CaseIterable { case always, unhappy, tap, off }

public enum PreviewState: Equatable {
    case exact(Int), uncertain(reason: Disruption), none
}

extension Disruption {
    public var spoken: String {
        switch self {
        case .exterior: return "The view is about to change."
        case .scheduled: return "Conditions are about to change."
        case .stopEnding: return "The stop is ending."
        case .pendingInput: return "Another move is pending."
        }
    }
}

public enum RuleStatus: Hashable {
    case pending, satisfied, violated
    var spoken: String {
        switch self {
        case .pending: return "pending"
        case .satisfied: return "yes"
        case .violated: return "no"
        }
    }
}

extension Species {
    public var riderName: String {
        switch self {
        case .cat: return "Cat"
        case .owl: return "Owl"
        case .parrot: return "Parrot"
        case .skunk: return "Skunk"
        case .bunny: return "Bunny"
        case .duckling: return "Duckling"
        case .parentDuck: return "Mum"
        case .dog: return "Dog"
        }
    }
}

/// One exhaustive translation serves the bubble, paper note and VoiceOver.
public enum RuleGlyph: Hashable {
    case near(Species), avoid(Species), alone, freshAir, bakery, quiet, company, window
    case sightline, openView, scenery(Scenery), likesNoise, sheltered, faceTravel, nearGroup

    public init(_ preference: Preference) {
        switch preference {
        case .near(let other): self = .near(other)
        case .avoid(let other): self = .avoid(other)
        case .alone: self = .alone
        case .freshAir: self = .freshAir
        case .bakery: self = .bakery
        case .quiet: self = .quiet
        case .company: self = .company
        case .window: self = .window
        case .sightline, .clearSightline: self = .sightline
        case .openView: self = .openView
        case .scenery(let scene): self = .scenery(scene)
        case .likesNoise: self = .likesNoise
        case .sheltered: self = .sheltered
        case .faceTravel: self = .faceTravel
        case .nearGroup: self = .nearGroup
        }
    }

    public var partner: Species? {
        switch self {
        case .near(let who), .avoid(let who): return who
        default: return nil
        }
    }

    /// Keep the original short glyph names for signs. Spoken and paper rows
    /// explain which seats count, using the actual links of this room.
    public func directionalPhrase(in graph: SeatGraph, venue: Venue) -> String {
        let request: String
        switch self {
        case .near(let other):
            request = venue == .bus ? phrase(in: venue) : "Near " + other.riderName
        case .avoid(let other): request = "Avoid " + other.riderName
        case .company: request = "Wants a neighbour"
        case .alone: request = "No neighbours"
        case .nearGroup: request = "Near the ducks"
        case .freshAir: request = "Fresh air"
        case .quiet: return "Wants quiet (no chatter within two seats)"
        case .bakery, .window, .sightline, .openView, .scenery, .likesNoise, .sheltered, .faceTravel:
            return phrase(in: venue)
        }
        return request + " (" + Adjacency.directions(in: graph) + ")"
    }

    public func phrase(in venue: Venue) -> String {
        switch self {
        case .near(let other): return "Wants to sit with " + other.riderName
        case .avoid(let other): return "Not next to " + other.riderName
        case .company: return "Wants a neighbour"
        case .nearGroup: return "Wants to sit with the group"
        case .alone: return "Wants an empty seat beside"
        case .faceTravel: return "Wants to face forward"
        case .quiet: return "Wants quiet"
        case .likesNoise: return "Loves the music"
        case .window: return "Window seat, please"
        case .openView: return "Wants the window facing the view"
        case .sightline:
            switch venue {
            case .theater: return "Needs to see the screen"
            case .concert: return "Needs to see the stage"
            case .wedding: return "Needs to see the arch"
            default: return "Needs a clear view"
            }
        case .sheltered: return "Wants shelter from spray and draft"
        case .freshAir: return "Needs fresh air"
        case .bakery: return "Loves the bakery smell"
        case .scenery(let scene):
            return "Wants to see the " + (scene == .nature ? "hills" : scene.rawValue)
        }
    }
}

public struct RuleLine: Equatable {
    public let text: String
    public let glyph: RuleGlyph
    public let need: Bool
    public let status: RuleStatus
    public let preview: Bool
    public let displayText: String

    init(
        text: String, glyph: RuleGlyph, need: Bool, status: RuleStatus, preview: Bool,
        displayText: String? = nil
    ) {
        self.text = text
        self.glyph = glyph
        self.need = need
        self.status = status
        self.preview = preview
        self.displayText = displayText ?? text
    }

    public var spoken: String {
        (preview ? "Preview. " : "") + displayText + ": " + status.spoken + "."
    }
}

public struct RuleReadout: Equatable {
    public let selected: Species?
    public let name, role: String
    public let cue, instruction: String?
    public let lines: [RuleLine]
    public let pips: [Bool]
    public let happy: Int
    public let preview: PreviewState
    public var previewHappy: Int? {
        if case .exact(let number) = preview { return number }
        return nil
    }
    public let satisfiedMask: UInt64
    private let rows: [[RuleLine]]
    public var allHappy: Bool { !pips.isEmpty && happy == pips.count }
    public var spoken: String {
        let header = role.isEmpty || role == name ? name : name + ", " + role
        return header + ". " + (cue.map { $0 + ". " } ?? "") + lines.map(\.spoken).joined(separator: " ")
    }

    /// A side-dependent wish needs its context on the sign itself. The
    /// detailed note and seat still announce individual verdicts and previews.
    var spokenSign: String {
        let required = lines.filter(\.need)
        if let cue, let wish = required.first(where: { $0.glyph == .openView }) {
            let header = role.isEmpty || role == name ? name : name + ", " + role
            let context = header + ". " + wish.displayText + ". " + cue + "."
            let other = required.filter { $0.glyph != .openView }.map(\.spoken)
            return ([context] + other).joined(separator: " ")
        }
        return name + " sign. " + required.map(\.spoken).joined(separator: " ")
    }

    public func signs(for who: Species, mode: SignMode) -> [RuleLine] {
        let must = rows[who.rawValue].filter(\.need)
        switch mode {
        case .always: return must
        case .unhappy: return must.contains { $0.status != .satisfied || $0.preview } ? must : []
        case .tap: return selected == who ? must : []
        case .off: return []
        }
    }

    public init(
        _ room: State, selected: Species? = nil, target: SeatID? = nil, inFlight: Bool = false,
        pendingInput: Bool = false
    ) {
        self.selected = selected
        let stage = room.stage
        instruction =
            stage.isTutorial && room.metrics.committed == 0
            ? "Drag Duckling to the seat beside Mum" : nil
        var forecast: State?
        var replacing: Move?
        var affected = Set<Species>()
        if let who = selected, let to = target, let from = room.seating.seat(of: who),
            let change = room.projected(who, to: to)
        {
            forecast = change
            // A retouch can replace a pending move. Its original displaced
            // rider stays put, so its badge also needs to leave Pending.
            if inFlight, room.retouch(at: from) == who,
                let old = room.swaps.first(where: { $0.move.mover == who }),
                room.tick + 1 - old.released <= room.tuning.confirmTicks
            {
                replacing = old.move
                if let displaced = old.move.displaced { affected.insert(displaced) }
            }
            // Include neighbours who remain satisfied. They still participated
            // in the hypothetical exchange. Long-distance changes are included below.
            let nearby =
                Adjacency.indices(of: from, in: room.graph) + Adjacency.indices(of: to, in: room.graph)
            for index in [from.raw, to.raw] + nearby {
                if let rider = room.seating.occupant(SeatID(index)) { affected.insert(rider) }
            }
        }
        let risk = forecast == nil ? nil : room.previewRisk(replacing: replacing, pendingInput: pendingInput)
        let projected = forecast ?? room
        var lights = [Bool]()
        var mask: UInt64 = 0
        var projectedHappy = 0
        var all = Array(repeating: [RuleLine](), count: Species.allCases.count)
        for who in stage.cast {
            let seated = room.seating.seat(of: who) != nil
            let moving = room.swaps.contains { $0.move != replacing && $0.move.touches(who) }
            let pending = !seated || moving || (inFlight && who == selected && forecast == nil)
            let rules = room.rules(who)
            var metAll = true
            var wouldMeetAll = true
            let ordered = rules.filter(\.need) + rules.filter { !$0.need }
            let results = ordered.map { rule -> (Bool, Bool) in
                let met = seated && room.satisfied(rule.preference, for: who)
                let next = forecast == nil ? met : projected.satisfied(rule.preference, for: who)
                if next != met { affected.insert(who) }
                return (met, next)
            }
            let unresolved = pending || (risk != nil && affected.contains(who))
            let preview = affected.contains(who) && !unresolved
            for (index, rule) in ordered.enumerated() {
                let (met, next) = results[index]
                if rule.need {
                    if met { mask |= UInt64(1) << (who.rawValue * 8 + index) }
                    if !met { metAll = false }
                    if !next { wouldMeetAll = false }
                }
                let glyph = RuleGlyph(rule.preference)
                let status: RuleStatus = unresolved ? .pending : (next ? .satisfied : .violated)
                let suffix = rule.need ? "" : " (bonus)"
                let text = glyph.phrase(in: stage.venue) + suffix
                let directional = glyph.directionalPhrase(in: stage.graph, venue: stage.venue) + suffix
                all[who.rawValue].append(
                    RuleLine(
                        text: text, glyph: glyph, need: rule.need, status: status, preview: preview,
                        displayText: directional))
            }
            if seated {
                lights.append(metAll)
                if wouldMeetAll { projectedHappy += 1 }
            }
        }
        rows = all
        pips = lights
        happy = lights.filter { $0 }.count
        if let risk {
            preview = .uncertain(reason: risk)
        } else if forecast != nil {
            preview = .exact(projectedHappy)
        } else {
            preview = .none
        }
        satisfiedMask = mask
        let world = Today(room)
        #if SWIFT_PACKAGE
            let visits = true
        #else
            let visits = BuildOptions.surprises
        #endif
        if let who = selected {
            name = who.riderName
            if let roles = stage.roles, roles.indices.contains(who.rawValue), !roles[who.rawValue].isEmpty {
                role = roles[who.rawValue]
            } else {
                role = who.riderName
            }
            var caption = world.context(room.rules(who))
            var note = all[who.rawValue]
            #if SWIFT_PACKAGE
                let stories = true
            #else
                let stories = BuildOptions.story
            #endif
            if stories && (1...48).contains(stage.id) {
                let optional: Preference?
                if who == .dog && stage.id >= 3 {
                    optional = .window
                } else if (who == .cat || who == .bunny) && stage.id >= 9 {
                    optional = .near(who == .cat ? .bunny : .cat)
                } else {
                    optional = nil
                }
                if let optional {
                    let glyph = RuleGlyph(optional)
                    if room.metrics.committed > 0 {
                        let met = room.satisfied(optional, for: who)
                        note.append(
                            RuleLine(
                                text: glyph.phrase(in: stage.venue) + " (postcard)", glyph: glyph,
                                need: false, status: met ? .satisfied : .violated, preview: false,
                                displayText: glyph.directionalPhrase(in: stage.graph, venue: stage.venue)
                                    + " (postcard)"))
                    } else {
                        caption = "Postcard · " + glyph.phrase(in: stage.venue)
                    }
                }
            }
            if let visit = StoryVisit(stage, enabled: visits), visit.rider == who {
                if visit.warning(at: room.tick) { caption = "A new wish is coming" }
                if room.tick >= visit.returnTick {
                    let mark = RuleGlyph(visit.wish)
                    let fulfilled = room.satisfied(visit.wish, for: who)
                    note.append(
                        RuleLine(
                            text: mark.phrase(in: stage.venue) + " (bonus)", glyph: mark,
                            need: false, status: fulfilled ? .satisfied : .violated, preview: false,
                            displayText: mark.directionalPhrase(in: stage.graph, venue: stage.venue)
                                + " (bonus)"))
                }
            }
            if ViewWindows.preference(in: room, for: who) != nil {
                caption = ViewWindows.caption(room.exterior)
            } else if who == .dog && ViewWindows.dogBlocksViews(in: stage) {
                caption = ViewWindows.dogNote
            }
            cue = GuidedRide.solved(room) ? GuidedRide.praise : caption
            lines = note
        } else {
            name = "Today at " + world.venue
            role = ""
            var checklist = world.checklist(room)
            let visit = StoryVisit(stage, enabled: visits)
            if GuidedRide.solved(room) {
                cue = GuidedRide.praise
            } else if let visit, visit.warning(at: room.tick) {
                cue = visit.rider.riderName + " will bring a new wish"
            } else if let visit, room.tick >= visit.returnTick && room.tick < visit.returnTick + 6 * Ride.hz {
                let glyph = RuleGlyph(visit.wish)
                cue = visit.rider.riderName + " is back"
                checklist.append(
                    RuleLine(
                        text: glyph.phrase(in: stage.venue) + " (bonus)", glyph: glyph,
                        need: false,
                        status: room.satisfied(visit.wish, for: visit.rider) ? .satisfied : .violated,
                        preview: false))
            } else {
                cue = nil
            }
            lines = checklist
        }
    }
}

/// The direction names match the two long rails of the roof-off plan.
private struct Today {
    let venue: String
    let twist: String
    let glyph: RuleGlyph
    let active: String
    let symbol: RuleGlyph
    let cueFamily: Family
    init(_ room: State) {
        let stage = room.stage
        func wants(_ aim: Preference) -> Bool {
            stage.cast.contains { who in
                room.rules(who).contains { $0.need && $0.preference == aim }
            }
        }
        func avoidPair() -> (Species, Species)? {
            for rider in stage.cast {
                for rule in room.rules(rider) where rule.need {
                    if case .avoid(let other) = rule.preference { return (rider, other) }
                }
            }
            return nil
        }
        switch stage.venue {
        case .bus:
            venue = "the bus stop"
            if stage.isTutorial {
                (twist, glyph) = ("Sit Duckling with Mum", .near(.parentDuck))
            } else if wants(.freshAir) {
                (twist, glyph) = ("Find some fresh air", .freshAir)
            } else if wants(.alone) {
                (twist, glyph) = ("Leave a seat free beside Bunny", .alone)
            } else if wants(.quiet) {
                (twist, glyph) = ("Find a quiet spot for Owl", .quiet)
            } else if wants(.openView) {
                (twist, glyph) = ("Seat Cat by the view-side windows", .openView)
            } else if wants(.window) {
                (twist, glyph) = ("Find the window seats", .window)
            } else if let (first, second) = avoidPair() {
                twist = "Keep " + first.riderName + " and " + second.riderName + " apart"
                glyph = .avoid(second)
            } else {
                (twist, glyph) = ("Find a neighbour", .company)
            }
        case .cafe:
            venue = "the café"
            if wants(.bakery) {
                (twist, glyph) = ("Seat bread fans by the kitchen", .bakery)
            } else {
                (twist, glyph) = ("Avoid the draft", .sheltered)
            }
        case .theater:
            venue = "the theater"
            (twist, glyph) = ("Keep the screen in view", .sightline)
        case .wedding:
            venue = "the wedding"
            if wants(.likesNoise) {
                (twist, glyph) = ("Seat music fans by the band", .likesNoise)
            } else if wants(.nearGroup) {
                (twist, glyph) = ("Seat friends with the ducks", .nearGroup)
            } else {
                (twist, glyph) = ("Keep the family together", .near(.parentDuck))
            }
        case .ferry:
            venue = "the ferry"
            if wants(.sheltered) {
                (twist, glyph) = ("Find shelter from spray", .sheltered)
            } else {
                (twist, glyph) = ("Find some fresh air", .freshAir)
            }
        case .concert:
            venue = "the concert"
            (twist, glyph) = ("Keep the stage in view", .sightline)
        }
        let view = room.exterior
        let side: String
        switch view.side {
        case .left: side = " at the top"
        case .right: side = " at the bottom"
        case .front: side = " ahead"
        case .both: side = " on both sides"
        case .none: side = ""
        }
        if let sun = room.litWindow {
            active = sun == 0 ? "Sun at the top" : "Sun at the bottom"
            symbol = .openView
            cueFamily = .view
        } else if let noise = room.noisyRow {
            active = noise == 0 ? "Noise in front" : "Noise in back"
            symbol = .quiet
            cueFamily = .noise
        } else {
            cueFamily = view.cue.family
            switch view.cue {
            case .landmark:
                let place: String
                switch view.scenery {
                case .stage, .screen: place = "Open view"
                case .nature: place = "Hills"
                default:
                    let value = view.scenery.rawValue
                    place = value.prefix(1).uppercased() + String(value.dropFirst())
                }
                (active, symbol) = (place + side, .scenery(view.scenery))
            case .tunnel: (active, symbol) = ("Tunnel" + side, .scenery(.tunnel))
            case .glare: (active, symbol) = ("Sunlight" + side, .openView)
            case .band: (active, symbol) = ("Band" + side, .likesNoise)
            case .construction: (active, symbol) = ("Road work" + side, .quiet)
            case .horn: (active, symbol) = ("Horn" + side, .quiet)
            case .bakery: (active, symbol) = ("Bakery cart" + side, .bakery)
            case .fishmarket: (active, symbol) = ("Fish market" + side, .freshAir)
            case .flowers: (active, symbol) = ("Flowers" + side, .freshAir)
            }
        }
    }

    func context(_ rules: [Rule]) -> String? {
        guard rules.contains(where: { $0.preference.family == cueFamily }) else { return nil }
        return active
    }

    func checklist(_ room: State) -> [RuleLine] {
        func goalsMet(_ applies: (Rule) -> Bool) -> RuleStatus {
            for who in room.stage.cast where room.seating.seat(of: who) != nil {
                for rule in room.rules(who) where rule.need && applies(rule) {
                    if !room.satisfied(rule.preference, for: who) { return .violated }
                }
            }
            return .satisfied
        }
        let checked = goalsMet { RuleGlyph($0.preference) == glyph }
        let context: RuleLine
        if room.stage.isTutorial {
            context = RuleLine(
                text: "Everyone needs a neighbour", glyph: .company, need: true,
                status: goalsMet { $0.preference == .company }, preview: false)
        } else if case .avoid = glyph {
            context = RuleLine(
                text: "Sit Duckling with Mum", glyph: .near(.parentDuck), need: true,
                status: goalsMet { $0.preference == .near(.parentDuck) }, preview: false)
        } else {
            context = RuleLine(
                text: active, glyph: symbol, need: true,
                status: goalsMet { $0.preference.family == cueFamily }, preview: false)
        }
        return [
            RuleLine(text: twist, glyph: glyph, need: true, status: checked, preview: false),
            context,
        ]
    }
}
