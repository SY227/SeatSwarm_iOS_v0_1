import SpriteKit
import UIKit
import os.signpost

/// Cloth edging is paint, not a target. The parent is clipped by the same
/// camera as the cushions. It sits below every seated or lifted passenger.
final class NeighbourRing {
    private let layer = SKNode()
    private var rims = [SKSpriteNode]()
    private var threads = [SKSpriteNode]()
    private var cursor = RingCursor()
    private var demonstration: SeatID?
    private var until: CGFloat = 0
    var seats: Set<SeatID> { cursor.visible?.seats ?? [] }
    var origin: SeatID? { cursor.visible?.origin }

    private static let solid = outline(dashed: false)
    private static let dashed = outline(dashed: true)
    private static func outline(dashed: Bool) -> SKTexture {
        Art.make(CGSize(width: 256, height: 228)) { c in
            let path = UIBezierPath(
                roundedRect: CGRect(x: 14, y: 14, width: 228, height: 200), cornerRadius: 52
            ).cgPath
            c.setLineCap(.round)
            if dashed { c.setLineDash(phase: 0, lengths: [23, 23]) }
            c.setLineWidth(22)
            c.setStrokeColor(Art.teal.cgColor)
            c.addPath(path)
            c.strokePath()
            c.setStrokeColor((dashed ? Art.spray : Art.cream).cgColor)
            c.setLineWidth(11)
            c.addPath(path)
            c.strokePath()
        }
    }

    private static let stitches = Art.make(CGSize(width: 160, height: 22)) { c in
        c.setLineCap(.round)
        for offset in stride(from: 15, to: 160, by: 32) {
            c.setStrokeColor(Art.teal.cgColor)
            c.setLineWidth(19)
            c.move(to: CGPoint(x: offset - 5, y: 11))
            c.addLine(to: CGPoint(x: offset + 5, y: 11))
            c.strokePath()
            c.setStrokeColor(Art.cream.cgColor)
            c.setLineWidth(10)
            c.move(to: CGPoint(x: offset - 5, y: 11))
            c.addLine(to: CGPoint(x: offset + 5, y: 11))
            c.strokePath()
        }
    }

    func install(in root: SKNode) {
        layer.zPosition = 5
        layer.isUserInteractionEnabled = false
        root.addChild(layer)
        SKTexture.preload([Self.solid, Self.dashed, Self.stitches]) {}
    }

    func prepare(_ count: Int) {
        reset()
        while rims.count < count {
            let edge = SKSpriteNode(texture: Self.solid)
            let thread = SKSpriteNode(texture: Self.stitches)
            edge.zPosition = 1
            for sprite in [edge, thread] {
                sprite.isUserInteractionEnabled = false
                sprite.isHidden = true
                layer.addChild(sprite)
            }
            rims.append(edge)
            threads.append(thread)
        }
    }

    func reset() {
        cursor = RingCursor()
        demonstration = nil
        layer.isHidden = true
        layer.removeAllActions()
        layer.alpha = 1
    }

    func teach(_ seat: SeatID, time: CGFloat, reduced: Bool) {
        demonstration = seat
        until = time + 1.2
        if !reduced {
            layer.run(.sequence([.fadeAlpha(to: 0.52, duration: 0.28), .fadeIn(withDuration: 0.32)]))
        }
    }

    func follow(
        _ room: State, in cabin: Cabin, focus: Species?, hover: SeatID?, time: CGFloat, reduced: Bool
    ) {
        if demonstration != nil && (focus != nil || time >= until) {
            demonstration = nil
            layer.removeAllActions()
            layer.alpha = 1
        }
        if reduced && layer.hasActions() {
            layer.removeAllActions()
            layer.alpha = 1
        }
        let source = focus.flatMap { room.seating.seat(of: $0) } ?? demonstration
        let quiet = focus.map { who in room.rules(who).contains { $0.preference == .quiet } } ?? false
        display(room, cabin: cabin, source: source, hover: hover, quiet: quiet)
    }

    private func display(_ room: State, cabin: Cabin, source: SeatID?, hover: SeatID?, quiet: Bool) {
        guard cursor.update(selected: source, hover: hover, quiet: quiet, graph: room.graph) else { return }
        let started = CACurrentMediaTime()
        os_signpost(.begin, log: Art.trace, name: "Ring layout")
        defer {
            os_signpost(.end, log: Art.trace, name: "Ring layout")
            ClarityTiming.record("ring", since: started)
        }
        guard let value = cursor.visible else { layer.isHidden = true; return }
        layer.isHidden = false
        let pitch = CGFloat(room.stage.layout?.pitch ?? 236)
        let start = cabin.head(value.origin)
        for node in rims where !node.isHidden { node.isHidden = true }
        for node in threads where !node.isHidden { node.isHidden = true }
        func draw(_ seat: SeatID, reach: Reach) {
            let point = cabin.head(seat)
            let edge = rims[seat.raw]
            edge.texture = reach.dashed ? Self.dashed : Self.solid
            edge.size = CGSize(width: pitch * 0.98, height: pitch * 0.90)
            edge.position = point
            edge.isHidden = false
            guard !reach.dashed else { return }
            let thread = threads[seat.raw]
            thread.isHidden = false
            thread.position = start.mixed(point, 0.5)
            thread.size = CGSize(
                width: max(pitch * 0.54, start.distance(to: point) - pitch * 0.80), height: 20)
            thread.zRotation = atan2(point.y - start.y, point.x - start.x)
        }
        for link in value.neighbours { draw(link.seat, reach: .neighbour(link.kind)) }
        for seat in value.outer { draw(seat, reach: .earshot) }
    }

    #if DEBUG || targetEnvironment(simulator)
        /// Exercise all source/target combinations against real SpriteKit hit geometry.
        func audit(_ room: State, cabin: Cabin) -> Bool {
            guard cabin.ready, rims.count >= room.graph.count,
                !layer.isUserInteractionEnabled, layer.children.allSatisfy({ !$0.isUserInteractionEnabled })
            else { return false }
            let saved = cursor.visible
            defer {
                display(
                    room, cabin: cabin, source: saved?.origin, hover: nil,
                    quiet: saved?.outer.isEmpty == false)
            }
            display(room, cabin: cabin, source: nil, hover: nil, quiet: false)
            let points = room.graph.ids.flatMap { [cabin.head($0), cabin.feet($0)] }
            let before = points.map { cabin.nearestRider($0, in: room) }
            for target in room.graph.ids {
                display(room, cabin: cabin, source: nil, hover: target, quiet: true)
                let expected = Set(Adjacency.neighbours(of: target, in: room.graph).map(\.seat))
                let actual = Set(
                    room.graph.ids.filter { !threads[$0.raw].isHidden && !rims[$0.raw].isHidden })
                guard origin == target, seats == expected, actual == expected,
                    points.map({ cabin.nearestRider($0, in: room) }) == before
                else { return false }
            }
            return true
        }
    #endif
}
