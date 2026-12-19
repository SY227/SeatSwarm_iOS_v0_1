import SpriteKit
import UIKit

/// The rider's posture, cushion and concern read from the same projected room.
/// Every node is installed once. The hint is a description, never an input event.
final class RiderFeel {
    static var pages: [SKTexture] { [ring, solid, tether, paw, paired, apart] }
    static var guidePaw: SKTexture { paw }
    static var guideRing: SKTexture { ring }
    static var guideDot: SKTexture { solid }

    private enum Mood {
        case delighted, content, uneasy, upset

        init(_ room: State, _ rider: Species) {
            if room.concern(rider) == nil {
                self = room.happy ? .delighted : .content
            } else {
                self = room.satisfaction(rider) < Ride.upset ? .upset : .uneasy
            }
        }
    }

    // Anchor at the cushion. Signed width turns a rider away. The artwork already
    // contains the folded wings, lowered ears, reaching feet and downcast eyes.
    // Scale X, scale Y, lean in radians, contact offset X/Y, reflected shade.
    // ci/readability.py samples these same poses against the original RGBA art.
    private static let crouch: [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] = [
        (-1.00, 1.00, -0.13, 4, -6, 0.20),
        (1.10, 0.975, 0.17, -4, 0, 0.26),
        (1.07, 0.94, 0.17, -5, 0, 0.23),
        (-0.97, 0.94, -0.16, -2, 0, 0.19),
        (1.12, 1.17, 0.09, 0, -2, 0.18),
        (1.09, 1.05, -0.23, 3, 0, 0.31),
        (1.05, 0.93, 0.18, -5, 0, 0.20),
        (1.13, 0.96, 0.14, -2, 0, 0.23),
    ]
    private static let upright: [CGFloat] = [1, 1, 1, 1, 1, 1.07, 1, 1]
    private static let shade = UIColor(red: 0.18, green: 0.17, blue: 0.40, alpha: 1)
    private static let violet = UIColor(red: 0.71, green: 0.60, blue: 1, alpha: 1)

    private var seats: [SKSpriteNode] = []
    private var tracks: [SKSpriteNode] = []
    private let target = SKSpriteNode()
    private let ghost = SKSpriteNode()
    private let thread = SKSpriteNode()
    private let join = SKSpriteNode()
    private var concernSeat: Int?
    private var concernStart: CGFloat = 0

    // Landing is visual only. A final solved room stops advancing simulation
    // ticks, so let its reaction finish on the unpaused presentation clock.
    private struct Touchdown {
        let tick: Int
        var firstFrame: CGFloat?
    }
    private var impacts = [Touchdown?](repeating: nil, count: Species.allCases.count)

    func commit(_ move: Move, tick: Int, reduced: Bool) {
        let mark: Touchdown? = reduced || !BuildOptions.juice ? nil : Touchdown(tick: tick, firstFrame: nil)
        impacts[move.mover.rawValue] = mark
        if let rider = move.displaced { impacts[rider.rawValue] = mark }
    }

    func motion(
        _ rider: Species, in bus: State, liftTime: CGFloat?, swap: Swap?, happy: Bool, time: CGFloat,
        reduced: Bool
    ) -> RiderMotion {
        let enabled = !reduced && BuildOptions.juice
        let index = rider.rawValue
        if let liftTime {
            impacts[index] = nil
            guard enabled else { return .still }
            let frame = Int(((time - liftTime) * CGFloat(Ride.hz)).rounded())
            return RiderMotion.lift(frame: frame)
        }
        if let swap {
            impacts[index] = nil
            let frame = bus.tick - swap.released
            let duration = bus.tuning.animTicks
            if !enabled { return .linear(frame: frame, duration: duration) }
            return RiderMotion.transfer(frame: frame, duration: duration, lead: swap.move.mover == rider)
        }
        guard let mark = impacts[index] else { return .still }
        let start = mark.firstFrame ?? time
        let frame = Int(((time - start) * CGFloat(Ride.hz)).rounded())
        guard enabled, bus.tick >= mark.tick, frame >= 0, frame < Ride.landFrames else {
            impacts[index] = nil
            return .still
        }
        if mark.firstFrame == nil { impacts[index]?.firstFrame = start }
        return RiderMotion.land(frame: frame, rider: rider, happy: happy)
    }

    func install(in root: SKNode) {
        for _ in Species.allCases {
            seats.append(root.sprite(Art.light, Art.gold, 224, 65, 4))
        }
        for _ in 0..<7 {
            let paw = root.sprite(Self.paw, .white, 54, 54, 42)
            paw.colorBlendFactor = 0
            tracks.append(paw)
        }
        thread.texture = Self.tether
        thread.zPosition = 8
        join.zPosition = 33
        join.size = CGSize(width: 53, height: 53)
        target.texture = Art.light
        target.color = Art.gold
        target.colorBlendFactor = 1
        target.blendMode = .add
        target.size = CGSize(width: 325, height: 154)
        target.zPosition = 9
        ghost.zPosition = 41
        ghost.color = Art.spray
        ghost.colorBlendFactor = 0.30
        for node in [thread, join, target, ghost] { root.addChild(node) }
        reset()
    }

    func reset() {
        for index in impacts.indices { impacts[index] = nil }
        for node in seats + tracks + [thread, join, target, ghost] {
            node.isHidden = true
        }
        concernSeat = nil
    }

    private func setHidden(_ hidden: Bool, on node: SKSpriteNode) {
        if node.isHidden != hidden { node.isHidden = hidden }
    }

    // Resolve the visible prefix once, including when a trail shrinks or disappears.
    private func showHint(trail: Int, destination: Bool) {
        for i in tracks.indices { setHidden(i >= trail, on: tracks[i]) }
        setHidden(!destination, on: target)
        setHidden(!destination, on: ghost)
    }

    func draw(
        _ bus: State, cabin: Cabin, preview: State?, lift: Lift?, focus: Species?, idle: Int, time: CGFloat,
        reduced: Bool
    ) {
        let t: CGFloat = reduced ? 0 : time
        let pulse = 0.5 + 0.5 * sin(t * 4.5)
        let room = preview ?? bus
        let hint = lift == nil && cabin.peekRider == nil && bus.swaps.isEmpty ? cabin.hint : nil
        if concernSeat != hint?.from {
            concernSeat = hint?.from
            concernStart = time
        }
        let age = max(0, time - concernStart)
        let accent = reduced ? 0 : sin(min(1, age / 0.95) * .pi)
        for p in cabin.passengers {
            let index = p.who.rawValue
            let seat = seats[index]
            guard let id = bus.seating.seat(of: p.who), !p.body.isHidden else {
                setHidden(true, on: seat)
                continue
            }
            let mood = Mood(room, p.who)
            let moving = lift?.rider == p.who || bus.swaps.contains { $0.move.touches(p.who) }
            posture(p, mood: mood, t: t, reduced: reduced || moving)
            let troubled = mood == .upset || mood == .uneasy
            let emphasis = hint?.from == id.raw ? accent : 0
            let selected = focus == p.who || cabin.peekRider == index
            setHidden(moving, on: seat)
            seat.position = cabin.feet(id).adding(0, 26)
            let texture = selected || troubled ? Self.ring : Self.solid
            if seat.texture !== texture { seat.texture = texture }
            seat.color = selected ? Art.cream : (troubled ? Self.violet : Art.gold)
            seat.alpha = selected ? 1 : (troubled ? 0.60 + pulse * 0.24 : 0.53)
            seat.setScale(selected ? 1.12 : 0.88 + pulse * 0.035 + emphasis * 0.18)
        }
        tether(room, cabin: cabin, show: lift == nil && bus.swaps.isEmpty, pulse: pulse)
        guard let hint, hint.level >= 2, bus.graph.contains(SeatID(hint.from)),
            bus.graph.contains(SeatID(hint.to)), let who = bus.seating.occupant(SeatID(hint.from))
        else {
            showHint(trail: 0, destination: false)
            return
        }
        let from = cabin.head(SeatID(hint.from))
        let to = cabin.feet(SeatID(hint.to))
        let end = to.adding(0, 20)
        let length = from.distance(to: end)
        let count = min(tracks.count, max(2, Int(length / 75)))
        showHint(trail: count, destination: hint.level >= 3)
        let phase = (t * 0.66).truncatingRemainder(dividingBy: 1)
        for i in 0..<count {
            let paw = tracks[i]
            let f = CGFloat(i + 1) / CGFloat(count + 1)
            let angle = atan2(end.y - from.y + 90 * .pi * cos(f * .pi), end.x - from.x)
            let step: CGFloat = i.isMultiple(of: 2) ? 10 : -10
            paw.position = from.mixed(end, f).adding(
                -sin(angle) * step, sin(f * .pi) * 90 + cos(angle) * step)
            paw.zRotation = angle - .pi / 2
            let beat = reduced ? 0.65 : max(0, 1 - 4 * abs(f - phase))
            paw.alpha = 0.63 + beat * 0.37
            paw.setScale(0.77 + beat * 0.40)
        }
        if hint.level >= 3 {
            target.alpha = 0.62 + 0.24 * pulse
            target.position = to
            let rider = cabin.passenger(who)
            let texture = rider.smiles.texture
            if ghost.texture !== texture { ghost.texture = texture }
            let size = rider.height * 0.82
            ghost.size = CGSize(width: size, height: size)
            ghost.position = to.adding(0, size * 0.46 + 12 * pulse)
            ghost.alpha = 0.38 + pulse * 0.18
        }
    }

    private func posture(_ p: Puppet, mood: Mood, t: CGFloat, reduced: Bool) {
        let i = p.who.rawValue
        let (width, height, angle, x, y, shade) = Self.crouch[i]
        let upset = mood == .upset
        let lift: CGFloat = reduced ? 0 : max(0, sin(t * 3 + CGFloat(i) * 0.26))
        let pleased = mood == .delighted
        let rise: CGFloat = pleased ? 1.035 : 1
        p.smiles.setScale(Self.upright[i] * rise)
        p.smiles.position.y = pleased ? 9 * lift : 0
        p.smiles.zRotation = pleased ? 0.046 * lift : 0
        p.frowns.position = CGPoint(x: x, y: y)
        p.frowns.xScale = upset ? width : abs(width) * 0.95
        p.frowns.yScale = upset ? height : height * 1.04
        p.frowns.zRotation = upset ? angle : -angle * 0.43
        p.frowns.color = Self.shade
        p.frowns.colorBlendFactor = upset ? shade : shade * 0.35
    }

    private func tether(_ room: State, cabin: Cabin, show: Bool, pulse: CGFloat) {
        guard show, cabin.peekRider == nil,
            let first = room.seating.seat(of: .duckling), let second = room.seating.seat(of: .parentDuck),
            room.rules(.duckling).contains(where: { $0.preference == .near(.parentDuck) })
                || room.rules(.parentDuck).contains(where: { $0.preference == .near(.duckling) })
        else {
            setHidden(true, on: thread)
            setHidden(true, on: join)
            return
        }
        let close = room.satisfied(.near(.parentDuck), for: .duckling)
        let a = cabin.head(first)
        let b = cabin.head(second)
        let center = a.mixed(b, 0.5)
        let distance = a.distance(to: b)
        thread.position = center
        thread.size = CGSize(width: distance, height: 14)
        thread.zRotation = atan2(b.y - a.y, b.x - a.x)
        thread.alpha = close ? 0.87 : 0.52 + 0.22 * pulse
        setHidden(false, on: thread)
        // A long line can cross another animal. Keep the knot behind its face.
        join.zPosition = distance > 415 ? 8.5 : 33
        let texture = close ? Self.paired : Self.apart
        if join.texture !== texture { join.texture = texture }
        join.position = center
        join.setScale(0.93 + pulse * 0.15)
        setHidden(false, on: join)
    }
}

private extension RiderFeel {
    static let ring = Art.make(CGSize(width: 288, height: 96)) { c in
        c.setStrokeColor(UIColor.white.cgColor)
        c.setLineWidth(13)
        c.strokeEllipse(in: CGRect(x: 10, y: 10, width: 268, height: 76))
    }

    static let solid = Art.make(CGSize(width: 288, height: 96)) { c in
        c.setFillColor(UIColor.white.cgColor)
        c.fillEllipse(in: CGRect(x: 12, y: 12, width: 264, height: 72))
    }

    static let tether = Art.make(CGSize(width: 640, height: 24)) { c in
        c.setLineCap(.round)
        c.setLineDash(phase: 0, lengths: [19, 34])
        for (color, thickness) in [(Art.cream, 20), (Art.coral, 12)] {
            c.setLineWidth(CGFloat(thickness))
            c.setStrokeColor(color.cgColor)
            c.move(to: CGPoint(x: 0, y: 12))
            c.addLine(to: CGPoint(x: 640, y: 12))
            c.strokePath()
        }
    }

    /// Each symbol is baked at most once, at a fixed point size for the small diorama.
    static func symbol(_ name: String, _ color: UIColor, rim: Bool = false) -> SKTexture {
        let config = UIImage.SymbolConfiguration(pointSize: 120, weight: .bold)
        let shape =
            UIImage(systemName: name, withConfiguration: config)
            ?? UIImage(systemName: "heart.fill", withConfiguration: config)
        return Art.make(CGSize(width: 152, height: 152)) { _ in
            guard let shape else { return }
            let scale = 128 / max(1, max(shape.size.width, shape.size.height))
            let w = shape.size.width * scale
            let h = shape.size.height * scale
            let area = CGRect(x: 76 - w / 2, y: 76 - h / 2, width: w, height: h)
            if rim {
                let stroke = shape.withTintColor(Art.shadow, renderingMode: .alwaysOriginal)
                for i in 0..<8 {
                    let a = CGFloat(i) * .pi / 4
                    stroke.draw(in: area.offsetBy(dx: cos(a) * 9, dy: sin(a) * 9))
                }
            }
            shape.withTintColor(color, renderingMode: .alwaysOriginal).draw(in: area)
        }
    }

    static let paw = symbol("pawprint.fill", Art.cream, rim: true)
    static let paired = symbol("heart.fill", Art.rose, rim: true)
    static let apart = symbol("heart.slash.fill", Art.rose, rim: true)
}

extension Cabin {
    /// A single translucent duplicate demonstrates the motion. Never emit a move.
    func clearDemonstration() {
        for node in root.children where node.name == "tutorialEcho" { node.removeFromParent() }
    }

    func teachDrag(_ rider: Species, from start: SeatID, to end: SeatID, still: Bool = false) {
        let puppet = passenger(rider)
        let copy = SKSpriteNode(texture: puppet.smiles.texture)
        copy.name = "tutorialEcho"
        copy.size = CGSize(width: puppet.height, height: puppet.height)
        copy.zPosition = 68
        copy.position = feet(start).adding(0, puppet.height / 2)
        copy.alpha = 0
        root.addChild(copy)
        if still {
            copy.alpha = 0.57
            copy.position = feet(end).adding(0, puppet.height / 2)
            copy.run(.sequence([.wait(forDuration: 1.2), .removeFromParent()]))
            return
        }
        let move = SKAction.move(to: feet(end).adding(0, puppet.height / 2), duration: 0.82)
        move.timingMode = .easeInEaseOut
        copy.run(
            .sequence([
                .fadeAlpha(to: 0.52, duration: 0.15), move, .fadeOut(withDuration: 0.2), .removeFromParent(),
            ]))
    }
}
