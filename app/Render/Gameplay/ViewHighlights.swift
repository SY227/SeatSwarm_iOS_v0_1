import SpriteKit
import UIKit

/// Window beams, seat edging and a shuttered window stay in the same
/// coordinate system as the cushions. They are paint, never hit targets.
final class ViewHighlights {
    private static let edge = Art.make(CGSize(width: 260, height: 228)) { context in
        let path = UIBezierPath(
            roundedRect: CGRect(x: 16, y: 16, width: 228, height: 196), cornerRadius: 48
        ).cgPath
        for (color, width) in [(Art.shadow, 24), (Art.gold, 17), (Art.ivory, 7)] {
            context.addPath(path)
            context.setLineWidth(CGFloat(width))
            context.setStrokeColor(color.cgColor)
            context.strokePath()
        }
    }
    private static let shutter = Art.make(CGSize(width: 96, height: 92)) { context in
        let path = UIBezierPath(
            roundedRect: CGRect(x: 6, y: 10, width: 84, height: 72), cornerRadius: 15
        ).cgPath
        context.addPath(path)
        context.setFillColor(Art.teal.cgColor)
        context.setStrokeColor(Art.ivory.cgColor)
        context.setLineWidth(6)
        context.drawPath(using: .fillStroke)
        context.setLineCap(.round)
        context.move(to: CGPoint(x: 48, y: 13))
        context.addLine(to: CGPoint(x: 48, y: 79))
        context.strokePath()
        context.setStrokeColor(Art.coral.cgColor)
        context.setLineWidth(13)
        context.move(to: CGPoint(x: 13, y: 80))
        context.addLine(to: CGPoint(x: 83, y: 12))
        context.strokePath()
    }
    static var pages: [SKTexture] { [edge, shutter] }

    private let layer = SKNode()
    private let warning = SKSpriteNode(texture: ViewHighlights.shutter)
    private var rims = [SKSpriteNode]()
    private var beams = [SKSpriteNode]()
    private var rider: Species?
    private var phase = -1
    private var dogSeat: SeatID?
    private var dogUntil: CGFloat?
    private var sweep: CGFloat?
    private(set) var wrongSeat: SeatID?

    #if targetEnvironment(simulator)
        var viewSeats: Set<SeatID> {
            guard !layer.isHidden else { return [] }
            return Set(beams.indices.filter { !beams[$0].isHidden && !rims[$0].isHidden }.map(SeatID.init))
        }
    #endif

    func prepare(_ room: State, cabin: Cabin) {
        if layer.parent == nil {
            layer.zPosition = 7
            warning.zPosition = 45
            layer.addChild(warning)
            cabin.root.addChild(layer)
        }
        reset()
        let pitch = CGFloat(room.stage.layout?.pitch ?? 236)
        warning.size = CGSize(width: pitch * 0.41, height: pitch * 0.39)
        while rims.count < room.graph.count {
            let rim = SKSpriteNode(texture: Self.edge)
            layer.addChild(rim)
            rims.append(rim)
            let beam = layer.sprite(ScenicArt.sightline, Art.gold, pitch, pitch, -1)
            beam.anchorPoint = CGPoint(x: 0.5, y: 0)
            beams.append(beam)
        }
        for i in rims.indices {
            rims[i].isHidden = true
            beams[i].isHidden = true
            guard i < room.graph.count else { continue }
            let seat = SeatID(i)
            let point = cabin.head(seat)
            let side = room.graph[seat].side
            let up = side == .left || (side == .both && point.y >= Art.planCenter.y)
            let gap = up ? Art.planSize.height - point.y : point.y
            rims[i].position = point
            rims[i].size = CGSize(width: pitch * 1.11, height: pitch)
            beams[i].position = point
            beams[i].size = CGSize(width: pitch * 0.9, height: gap + 100)
            beams[i].yScale = up ? 1 : -1
        }
    }

    func reset() {
        layer.isHidden = true
        warning.isHidden = true
        wrongSeat = nil
        rider = nil
        dogSeat = nil
        dogUntil = nil
        sweep = nil
        phase = -1
    }

    func draw(_ room: State, focus: Species?, hover: SeatID?, time: CGFloat, reduced: Bool) {
        guard let focus else {
            if rider != nil { reset() }
            return
        }
        let dog = focus == .dog ? room.seating.seat(of: .dog) : nil
        if rider != focus || phase != room.phase || dog != dogSeat {
            let wasFollowing = rider == focus && !layer.isHidden
            let wish = ViewWindows.preference(in: room, for: focus)
            let tall = dog != nil && ViewWindows.dogBlocksViews(in: room.stage)
            if rider != focus || dog != dogSeat { dogUntil = tall ? time + 1.6 : nil }
            rider = focus
            phase = room.phase
            dogSeat = dog
            sweep = wasFollowing && wish != nil && !reduced ? time : nil
            layer.isHidden = wish == nil && !tall
            wrongSeat = nil
            warning.isHidden = true
            guard !layer.isHidden else { return }
            for id in room.graph.ids {
                let open = wish.map { ViewWindows.qualifies(id, for: $0, in: room) } ?? false
                let blocked = tall && ViewWindows.behindDog(id, in: room)
                let rim = rims[id.raw]
                rim.isHidden = !open && !blocked
                rim.color = Art.coral
                rim.colorBlendFactor = blocked ? 0.78 : 0
                rim.alpha = 1
                let beam = beams[id.raw]
                beam.isHidden = !open
                beam.alpha = 0.78
            }
        }
        guard !layer.isHidden else { return }
        if let dogUntil, time >= dogUntil {
            layer.isHidden = true
            return
        }
        let wrong = hover.flatMap { id -> SeatID? in
            guard dogSeat == nil, room.graph.contains(id), beams[id.raw].isHidden else { return nil }
            return id
        }
        if wrongSeat != wrong {
            wrongSeat = wrong
            if let wrong {
                let rim = rims[wrong.raw]
                warning.position = rim.position.adding(-rim.size.width * 0.35, rim.size.height * 0.25)
            }
            warning.isHidden = wrong == nil
        }
        // Reveal the newly valid side in travel order. No stale rim
        // survives the tick on which a window stops qualifying.
        if let start = sweep {
            let elapsed = reduced ? 1 : time - start
            for i in beams.indices where !beams[i].isHidden {
                let delay = 0.26 * beams[i].position.x / Art.planSize.width
                let t = min(1, max(0, (elapsed - delay) / 0.26))
                beams[i].alpha = 0.78 + 0.22 * sin(t * .pi)
                rims[i].alpha = 0.66 + t * 0.34
            }
            if elapsed >= 0.52 { sweep = nil }
        }
    }
}
