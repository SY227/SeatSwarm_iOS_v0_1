/// Closed, axis-aligned polygons in drawing coordinates. Y increases from the
/// far wall toward the near wall. The integer representation keeps parsing,
/// projection and replays independent of the graphics toolkit.
public struct PlanRect: Decodable, Equatable {
    public let x: Int, y: Int, width: Int, height: Int

    public func contains(x px: Int, y py: Int) -> Bool {
        px >= x && px <= x + width && py >= y && py <= y + height
    }

    public func distanceSquared(to seat: Cushion) -> Int {
        let dx = max(0, abs(2 * seat.x - 2 * x - width) - width) / 2
        let dy = max(0, abs(2 * seat.y - 2 * y - height) - height) / 2
        return dx * dx + dy * dy
    }

    public func intersects(_ seat: Cushion, diameter: Int) -> Bool {
        abs(2 * seat.x - 2 * x - width) < diameter + width
            && abs(2 * seat.y - 2 * y - height) < diameter + height
    }
}

public struct PlanZone: Decodable, Equatable {
    public let tag: String
    public let bounds: PlanRect
}

public struct FloorPlan: Decodable, Equatable {
    public let width: Int, height: Int, pitch: Int
    public let travel: Bool
    public let walls: [PlanRect], aisle: [PlanRect], doors: [PlanRect]
    public let tables: [PlanRect], focus: [PlanRect], windows: [PlanRect]
    public let zones: [PlanZone]

    /// Only the seat coordinates and polygons are inputs. Rebuild the other
    /// fields independently so a stale hand-authored graph cannot ship.
    public func derive(_ seats: [Cushion]) throws -> [Cushion] {
        let rectangles = walls + aisle + doors + tables + focus + windows + zones.map(\.bounds)
        guard (2...16).contains(seats.count), (200...512).contains(pitch),
            (pitch...4096).contains(width), (pitch...4096).contains(height),
            !walls.isEmpty, !windows.isEmpty, !focus.isEmpty, !aisle.isEmpty, !doors.isEmpty,
            rectangles.allSatisfy({
                (1...width).contains($0.width) && (1...height).contains($0.height)
                    && (0...(width - $0.width)).contains($0.x) && (0...(height - $0.height)).contains($0.y)
            }),
            seats.allSatisfy({ (0...width).contains($0.x) && (0...height).contains($0.y) }),
            aisle.allSatisfy({ min($0.width, $0.height) * 5 >= 3 * pitch })
        else { throw StageError.invalidPlacement }
        let rows = Set(seats.map { travel ? -$0.x : $0.y }).sorted()
        let columns = Set(seats.map { travel ? $0.y : $0.x }).sorted()
        var edges = Array(repeating: [Int](), count: seats.count)
        var across = Array<Int?>(repeating: nil, count: seats.count)
        for (i, p) in seats.enumerated() {
            guard !(aisle + doors).contains(where: { $0.intersects(p, diameter: pitch) }) else {
                throw StageError.invalidPlacement
            }
            for (j, q) in seats.enumerated() where i != j {
                let dx = abs(p.x - q.x), dy = abs(p.y - q.y)
                let distance = dx * dx + dy * dy
                let overlap = max(0, pitch - dx) * max(0, pitch - dy)
                guard overlap * 20 <= pitch * pitch else { throw StageError.invalidPlacement }
                if 16 * distance <= 25 * pitch * pitch {
                    edges[i].append(j)
                } else if 4 * distance < 9 * pitch * pitch {
                    throw StageError.links
                }
                // A shared tabletop only pairs seats facing each other along
                // the same axis or diametrically across a round table.
                for table in tables where table.contains(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2) {
                    let centeredX = 2 * table.x + table.width == p.x + q.x
                    let centeredY = 2 * table.y + table.height == p.y + q.y
                    if (centeredX && (dy == 0 || (centeredY && table.width == table.height)))
                        || (centeredY && dx == 0)
                    {
                        guard across[i] == nil else { throw StageError.links }
                        across[i] = j
                    }
                }
            }
        }
        return try seats.enumerated().map { i, p in
            var reached = Set([i]), frontier = [i]
            while let from = frontier.popLast() {
                for edge in edges[from] where reached.insert(edge).inserted { frontier.append(edge) }
            }
            guard let group = reached.min(),
                let row = rows.firstIndex(of: travel ? -p.x : p.y),
                let column = columns.firstIndex(of: travel ? p.y : p.x)
            else { throw StageError.partition }
            let aligned = seats.indices.filter { j in
                let q = seats[j]
                return travel ? q.y == p.y && q.x > p.x : q.x == p.x && q.y < p.y
            }
            let front = aligned.min { a, b in
                travel ? seats[a].x < seats[b].x : seats[a].y > seats[b].y
            }
            let glass = windows.contains { 4 * $0.distanceSquared(to: p) <= pitch * pitch }
            let side: Side = glass ? (2 * p.y < height ? .left : .right) : .none
            var tags = zones.filter { $0.bounds.contains(x: p.x, y: p.y) }.map(\.tag)
            if glass { tags.append("window") }
            return Cushion(
                x: p.x, y: p.y, row: row, column: column, group: group, side: side, neighbors: edges[i],
                front: front, across: across[i], tags: tags.sorted())
        }
    }
}

/// The only droppable and drawable seats are the validated graph's slots.
/// Props have no SeatID. Unit rectangles stay in integer floor-plan coordinates.
public struct SeatSlot: Equatable {
    public let id: SeatID
    public let frame: PlanRect
    public let tags: Set<String>
}

public enum Prop: Equatable {
    case table(PlanRect), cart(PlanRect), speaker(PlanRect), cab(PlanRect)
}

public struct VenueLayout: Equatable {
    public let slots: [SeatSlot]
    public let props: [Prop]

    // SeatGraph validates at least two positions and all references first.
    init(_ seats: [Cushion], plan: FloorPlan?) {
        let pitch = plan?.pitch ?? 236
        slots = seats.enumerated().map { index, point in
            let frame = PlanRect(
                x: point.x - pitch / 2, y: point.y - pitch / 2, width: pitch, height: pitch)
            return SeatSlot(id: SeatID(index), frame: frame, tags: Set(point.tags))
        }
        var objects = plan?.tables.map(Prop.table) ?? []
        if let plan, plan.travel, let cab = plan.focus.first { objects.append(.cab(cab)) }
        props = objects
    }
}
