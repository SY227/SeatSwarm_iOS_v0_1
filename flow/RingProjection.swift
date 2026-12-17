#if SWIFT_PACKAGE
    import SeatCore
#endif

/// The only edges in a ring come from a seat, never from a passenger score.
/// Earshot can extend a second hop without changing direct neighbours.
public struct RingProjection {
    public let origin: SeatID
    public let neighbours: [Neighbour]
    public let seats: Set<SeatID>
    public let outer: Set<SeatID>

    public init(origin: SeatID, graph: SeatGraph, quiet: Bool = false) {
        self.origin = origin
        neighbours = Adjacency.neighbours(of: origin, in: graph)
        seats = Set(neighbours.map(\.seat))
        outer = quiet ? Adjacency.earshot(of: origin, in: graph).subtracting(seats) : []
    }
}

/// One per cabin, cleared on a new room. Repeated touch samples on an unchanged
/// seat reuse the projection. There is no clock, scoring query or input handler.
public struct RingCursor {
    public private(set) var visible: RingProjection?
    private var quiet = false
    public init() {}

    @discardableResult
    public mutating func update(
        selected: SeatID?, hover: SeatID?, quiet: Bool, graph: SeatGraph
    ) -> Bool {
        let origin = hover ?? selected
        guard origin != visible?.origin || (origin != nil && self.quiet != quiet) else { return false }
        self.quiet = quiet
        visible = origin.map { RingProjection(origin: $0, graph: graph, quiet: quiet) }
        return true
    }
}
