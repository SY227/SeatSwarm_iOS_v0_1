/// The same label travels with a seat through evaluation, preview and speech.
public enum NeighbourKind: CaseIterable, Hashable, Sendable {
    case bench, facing, rowAhead, rowBehind
}

public struct Neighbour: Hashable, Sendable {
    public let seat: SeatID
    public let kind: NeighbourKind
}

public enum Reach: Hashable, Sendable {
    case neighbour(NeighbourKind)
    case earshot

    public var dashed: Bool {
        switch self {
        case .neighbour: return false
        case .earshot: return true
        }
    }

    public var phrase: String {
        switch self {
        case .neighbour(.bench): return "beside"
        case .neighbour(.facing): return "across"
        case .neighbour(.rowAhead): return "ahead"
        case .neighbour(.rowBehind): return "behind"
        case .earshot: return "within earshot"
        }
    }

    public var spoken: String {
        switch self {
        case .neighbour(.bench): return "beside you"
        case .neighbour(.facing): return "across the table"
        case .neighbour(.rowAhead): return "in the row ahead"
        case .neighbour(.rowBehind): return "in the row behind"
        case .earshot: return "within earshot"
        }
    }
}

/// Label the validated links once at load time. The evaluator does no geometry
/// scans, collection building or string work during a forecast.
public struct Adjacency: Equatable {
    private let direct: [[Neighbour]]
    private let audibleSeats: [Set<SeatID>]
    private let description: String

    init(seats: [Cushion], travel: Bool, links: [[Int]], audible: [[Int]]) {
        var kinds = Set<NeighbourKind>()
        direct = links.enumerated().map { index, destinations in
            let source = seats[index]
            return destinations.map { target in
                let other = seats[target]
                let kind: NeighbourKind
                if source.across == target {
                    // Some café seats are linked by both the table and the bench.
                    kind = .facing
                } else if travel || source.row == other.row {
                    // Travel layouts have longitudinal ferry benches or transverse bus benches.
                    kind = .bench
                } else {
                    kind = other.row < source.row ? .rowAhead : .rowBehind
                }
                kinds.insert(kind)
                return Neighbour(seat: SeatID(target), kind: kind)
            }
        }
        audibleSeats = audible.map { Set($0.map(SeatID.init)) }
        if kinds.contains(.rowBehind) || kinds.contains(.rowAhead) {
            description = NeighbourKind.allCases.filter { kinds.contains($0) }
                .map { Reach.neighbour($0).phrase }.joined(separator: ", ")
        } else if kinds.contains(.facing) {
            description = kinds.contains(.bench) ? "bench or across the table" : "across the table"
        } else {
            description = travel ? "same bench" : "same row"
        }
    }

    public static func neighbours(of seat: SeatID, in graph: SeatGraph) -> [Neighbour] {
        guard graph.contains(seat) else { return [] }
        return graph.adjacency.direct[seat.raw]
    }

    public static func earshot(of seat: SeatID, in graph: SeatGraph) -> Set<SeatID> {
        guard graph.contains(seat) else { return [] }
        return graph.adjacency.audibleSeats[seat.raw]
    }

    public static func directions(in graph: SeatGraph) -> String {
        graph.adjacency.description
    }

    /// Existing integer-indexed forecast, story and Daily callers share the same links.
    public static func indices(of seat: SeatID, in graph: SeatGraph) -> [Int] {
        guard graph.contains(seat) else { return [] }
        return graph.links(seat)
    }
}
