import Foundation

#if SWIFT_PACKAGE
    import SeatCore
#endif

public enum PeekStatus: String, CaseIterable {
    case unhappy, unseated, happy
}

/// A settled glance at the cast. The full rule and its reach remain available
/// through VoiceOver and by opening the rider's existing note.
public struct PeekRow: Equatable {
    public let rider: Species
    public let status: PeekStatus
    public let glyph: RuleGlyph?
    public let text: String
    public let spoken: String

    init(_ who: Species, room: State) {
        let first = room.rules(who).first { $0.need && !room.satisfied($0.preference, for: who) }
        self.init(
            who, room: room, seated: room.seating.seat(of: who) != nil,
            mark: first.map { RuleGlyph($0.preference) })
    }

    /// All settled seated rows for this rider in this room. Use the same
    /// grammar for preflight as for a live change of scenery.
    public static func presentations(for who: Species, in room: State) -> [PeekRow] {
        var rows = [PeekRow(who, room: room, seated: true, mark: nil)]
        for rule in room.rules(who) where rule.need {
            let option = PeekRow(who, room: room, seated: true, mark: RuleGlyph(rule.preference))
            if !rows.contains(option) { rows.append(option) }
        }
        return rows
    }

    private init(_ who: Species, room: State, seated: Bool, mark: RuleGlyph?) {
        rider = who
        glyph = mark
        let state: PeekStatus = seated ? (mark == nil ? .happy : .unhappy) : .unseated
        status = state
        let phrase = mark?.directionalPhrase(in: room.graph, venue: room.stage.venue)
        let label = who.riderName + ", " + state.rawValue + (phrase.map { ", " + $0 } ?? "")
        // The six direct wishes already name the direction in directionalPhrase.
        if mark == .quiet {
            spoken = label + ". Neighbours: " + Adjacency.directions(in: room.graph) + "."
        } else {
            spoken = label
        }
        text = mark?.peekPhrase(in: room.stage.venue) ?? (seated ? "Happy" : "Unseated")
    }
}

extension RuleGlyph {
    /// The short label is paired with a full glyph even on a phone's narrow rail.
    func peekPhrase(in venue: Venue) -> String {
        switch self {
        case .near(let who): return "Near " + who.riderName
        case .avoid(let who): return "Avoid " + who.riderName
        case .company: return "A neighbour"
        case .nearGroup: return "Near group"
        case .alone: return "Sit alone"
        case .faceTravel: return "Face forward"
        case .quiet: return "Quiet seat"
        case .likesNoise: return "Near music"
        case .window: return "Window seat"
        case .openView: return "View-side window"
        case .sightline:
            switch venue {
            case .theater: return "See screen"
            case .concert: return "See stage"
            case .wedding: return "See arch"
            case .bus, .cafe, .ferry: return "Clear view"
            }
        case .sheltered: return "Shelter"
        case .freshAir: return "Fresh air"
        case .bakery: return "Bakery smell"
        case .scenery(let scene): return "See " + (scene == .nature ? "hills" : scene.rawValue)
        }
    }
}

public struct PeekList {
    public private(set) var rows: [PeekRow] = []
    private var stage: UInt64?
    private var mask: UInt64?
    private var seated = 0

    public init() {}

    /// The mask comes from the committed board, never the hover forecast.
    /// A held finger, a buffered move or an animation freezes the prior order.
    @discardableResult
    public mutating func refresh(_ room: State, reading: RuleReadout, dragging: Bool) -> Bool {
        let changedStage = stage != room.stage.fingerprint
        guard changedStage || (!dragging && room.swaps.isEmpty && room.buffered.isEmpty) else {
            return false
        }
        var occupied = 0
        for rider in room.stage.cast where room.seating.seat(of: rider) != nil {
            occupied |= 1 << rider.rawValue
        }
        guard changedStage || mask != reading.satisfiedMask || seated != occupied else {
            return false
        }
        stage = room.stage.fingerprint
        mask = reading.satisfiedMask
        seated = occupied
        let cast = room.stage.cast.map { PeekRow($0, room: room) }
        let ordered = PeekStatus.allCases.flatMap { status in cast.filter { $0.status == status } }
        guard changedStage || rows != ordered else { return false }
        rows = ordered
        return true
    }
}
