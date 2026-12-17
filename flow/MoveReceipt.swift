#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Journal the moves still on the board. RideHistory rewinds entire states,
/// including both counters. In a command replay, a successful raw undo
/// increments undos instead. Reading the pair covers both without a UI tally.
public struct MoveReceipt: Equatable {
    public let moves: Int
    public let par: Int
    private let goldTicks: Int?
    private let streetOpens: Bool

    public init(_ room: State) {
        moves = max(0, room.metrics.committed - room.metrics.undos)
        par = room.stage.lanterns.moves
        let bar = room.stage.lanterns.bar
        goldTicks = bar?.gold.ticks
        if let bar, bar.includesChange, case .event(let tick) = bar.gate {
            streetOpens = room.stage.timeline.contains { $0.at == tick && $0.scenery == .street }
        } else {
            streetOpens = false
        }
    }

    public var slots: Range<Int> { 0..<max(moves, par) }
    public func punched(_ slot: Int) -> Bool { (0..<moves).contains(slot) }
    public func dotted(_ slot: Int) -> Bool { (0..<par).contains(slot) }
    public var spoken: String { moves == 1 ? "1 move" : "\(moves) moves" }

    /// The displayed time admits the last gold tick and excludes the next
    /// tick. Integer hundredths preserve that boundary at simulation speed.
    private static func hundredths(_ ticks: Int) -> Int {
        (ticks * 100 + Ride.hz - 1) / Ride.hz
    }

    public var goldHundredths: Int? { goldTicks.map(Self.hundredths) }

    public static func seconds(_ ticks: Int) -> String {
        let limit = hundredths(ticks)
        let whole = limit / 100
        let fraction = limit % 100
        if fraction == 0 { return "\(whole)" }
        if fraction.isMultiple(of: 10) { return "\(whole).\(fraction / 10)" }
        let lead = fraction < 10 ? "0" : ""
        return "\(whole).\(lead)\(fraction)"
    }

    public var completion: String {
        let summary = "\(spoken) · par \(par)"
        guard let goldTicks else { return summary }
        if streetOpens { return summary + " · Gold for all happy when the street opens" }
        return summary + " · Gold for all happy by \(Self.seconds(goldTicks)) s"
    }
}
