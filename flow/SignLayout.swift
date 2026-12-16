/// Fixed-point placement in whole display points. Y grows toward the bottom
/// of the clipped room. The exact same solver runs in SpriteKit and Linux.
public struct SignBox: Equatable {
    public let x, y, width, height: Int
    public init(x: Int, y: Int, width: Int, height: Int) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
    public var right: Int { x + width }
    public var bottom: Int { y + height }
    public var area: Int { width * height }
    public var iconSize: Int { height * 17 / 22 }
    public var badgeSize: Int { height * 10 / 22 }
    public func overlap(_ b: SignBox) -> Int {
        let across = max(0, min(right, b.right) - max(x, b.x))
        let down = max(0, min(bottom, b.bottom) - max(y, b.y))
        return across * down
    }
}

public struct SignAnchor: Equatable {
    public let x, foot, height, count: Int
    public init(x: Int, foot: Int, height: Int, count: Int) {
        self.x = x
        self.foot = foot
        self.height = height
        self.count = count
    }
    /// Envelope of eyes, beak and cheeks, including the crouched pose.
    public var face: SignBox {
        let radius = height * 33 / 100
        return SignBox(
            x: x - radius, y: foot - height * 79 / 100,
            width: 2 * radius, height: height * 43 / 100)
    }
}

/// Cache a single projected frame. Idle breathing, tint changes and changing
/// rule badges leave the projected geometry alone.
public final class SignCache {
    private var last = [SignAnchor]()
    private var size = 0
    private var width = 0
    private var height = 0
    private var boxes = [SignBox]()
    public private(set) var recomputations = 0
    public init() {}

    public func place(_ anchors: [SignAnchor], width: Int, height: Int, size: Int) -> [SignBox] {
        if size == self.size && width == self.width && height == self.height && anchors == last {
            return boxes
        }
        recomputations += 1
        last = anchors
        self.size = size
        self.width = width
        self.height = height
        boxes = SignLayout.place(anchors, width: width, height: height, size: size)
        return boxes
    }
}

public enum SignLayout {
    public static func height(for rider: Int, tablet: Bool) -> Int {
        let base = max(22, (rider * 42 + 99) / 100)
        return tablet ? (base * 5 + 3) / 4 : base
    }

    public static func place(_ anchors: [SignAnchor], width: Int, height: Int, size: Int) -> [SignBox] {
        let h = max(22, size)
        var obstacles = anchors.map(\.face)
        let empty = SignBox(x: 0, y: 0, width: 0, height: 0)
        var boxes = Array(repeating: empty, count: anchors.count)
        // Reserve the broadest bubbles first. Stable indices break equal-width ties.
        let order = anchors.indices.sorted { anchors[$0].count > anchors[$1].count }
        for index in order {
            let a = anchors[index]
            guard a.count > 0 else { continue }
            let w = ((a.count == 1 ? 28 : 52) + (a.count > 2 ? 8 : 0)) * h / 22
            let baseX = a.x - w / 2
            let baseY = a.foot - a.height * 9 / 10 - 6 - h
            var bestCost = Int.max
            var best = empty
            func test(_ dx: Int, _ dy: Int) -> Bool {
                let x = max(0, min(width - w, baseX + dx))
                let y = max(0, min(height - h, baseY + dy))
                let box = SignBox(x: x, y: y, width: w, height: h)
                var cost = abs(x - baseX) + abs(y - baseY)
                for other in obstacles {
                    let pixels = box.overlap(other)
                    if pixels * 10 > min(box.area, other.area) { return false }
                    cost += pixels
                }
                if cost < bestCost { best = box; bestCost = cost }
                return true
            }
            if !test(0, 0) {
                for dy in [0, 4, -4, 8, -8, 12, -12, h + 2, -h - 2] {
                    for dx in [0, -7, 7, -14, 14] { _ = test(dx, dy) }
                    if bestCost <= 14 { break }
                }
            }
            // At the edge of a pinch there may be no room above a clipped
            // head. Stack in the nearest available gap beside the seat.
            if best == empty {
                for dx in [a.height / 3 + w / 2, -a.height / 3 - w / 2] {
                    for dy in stride(from: -h, through: a.height + h, by: max(4, h / 4)) {
                        if test(dx, dy) { break }
                    }
                }
            }
            if best == empty {
                // A first-fit scan only visits points in the usable aperture.
                // Stop at the first gap, rather than scoring the full grid.
                search: for y in stride(from: 0, through: height, by: h / 2) {
                    for x in stride(from: 0, through: width, by: w / 2) {
                        if test(x - baseX, y - baseY) { break search }
                    }
                }
            }
            boxes[index] = best
            if best != empty { obstacles.append(best) }
        }
        return boxes
    }
}
