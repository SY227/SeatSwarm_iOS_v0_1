#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Projected rider centers in points, relative to the crop's upper-left corner.
public struct MarkerTarget: Equatable {
    public let rider: Species
    public let x, y: Int
    public let unhappy: Bool

    public init(rider: Species, x: Int, y: Int, unhappy: Bool) {
        self.rider = rider
        self.x = x
        self.y = y
        self.unhappy = unhappy
    }
}

/// The only initializer derives its origin from a viewport edge, never from
/// an arbitrary UI coordinate. Reserve two rows in each paper column.
public struct GutterRect: Equatable {
    public let box: SignBox

    /// The strip has a separate 44-point region below the header.
    /// In tiny preview widths two rows of 22 pt still fit all eight riders.
    fileprivate init(topOf port: Viewport, index: Int, count: Int) {
        let columns = max(1, min(count, port.width / 22))
        let rows = (count + columns - 1) / columns
        let side = max(22, min(44 / rows, port.width / columns))
        let start = (port.width - min(columns, count - index / columns * columns) * side) / 2
        box = SignBox(
            x: start + index % columns * side, y: -8 - side * (rows - index / columns),
            width: side, height: side)
    }

    fileprivate init(_ port: Viewport, left: Bool, lane: Int, index: Int, count: Int) {
        let columns = (count + 1) / 2
        let size = min(count <= 3 ? 44 : 26, lane / max(1, count <= 3 ? count : columns))
        let perRow = max(1, lane / size)
        let col = index % perRow
        let row = index / perRow
        let x = left ? -8 - size * (col + 1) : port.width + 8 + size * col
        box = SignBox(x: x, y: 1 + size * row, width: size, height: size)
    }
}

public struct OffscreenMarker: Equatable {
    public enum Direction: Equatable { case above, below, left, right }
    public let rider: Species
    public let gutter: GutterRect
    public let direction: Direction

    fileprivate init(target: MarkerTarget, viewport: Viewport, rect: GutterRect) {
        rider = target.rider
        gutter = rect
        if target.x < 0 {
            direction = .left
        } else if target.x >= viewport.width {
            direction = .right
        } else {
            direction = target.y < 0 ? .above : .below
        }
    }
}

public struct Viewport: Equatable {
    public let width, height: Int

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    public func includes(_ target: MarkerTarget) -> Bool {
        target.x >= 0 && target.x < width && target.y >= 0 && target.y < height
    }

    public func markers(for targets: [MarkerTarget], lane: Int) -> [OffscreenMarker] {
        if lane < 88 {
            let cut = targets.filter { $0.unhappy && !includes($0) }
            return cut.enumerated().map { index, target in
                let rect = GutterRect(topOf: self, index: index, count: cut.count)
                return OffscreenMarker(target: target, viewport: self, rect: rect)
            }
        }
        var left = [MarkerTarget]()
        var right = [MarkerTarget]()
        for target in targets where target.unhappy && !includes(target) {
            if target.x < width / 2 { left.append(target) } else { right.append(target) }
        }
        var result = [OffscreenMarker]()
        for group in [left, right] where !group.isEmpty {
            for (i, t) in group.enumerated() {
                let box = GutterRect(
                    self, left: t.x < width / 2, lane: lane, index: i, count: group.count)
                result.append(OffscreenMarker(target: t, viewport: self, rect: box))
            }
        }
        return result
    }
}
