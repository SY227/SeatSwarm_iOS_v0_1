import SpriteKit
import UIKit

/// The rider's posture, cushion and concern read from the same projected room.
/// Every node is installed once. The hint is a description, never an input event.
final class RiderFeel {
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
    private static let leaf = UIColor(red: 0.31, green: 0.84, blue: 0.44, alpha: 1)

    private var seats: [SKSpriteNode] = []
    private var reactions: [SKSpriteNode] = []
    private var tracks: [SKSpriteNode] = []
    private let thought = SKSpriteNode()
    private let icon = SKSpriteNode()
    private let target = SKSpriteNode()
    private let ghost = SKSpriteNode()
    private let thread = SKSpriteNode()
    private let join = SKSpriteNode()
    private var concernSeat: Int?
    private var concernStart: CGFloat = 0

    func install(in root: SKNode) {
        for _ in Species.allCases {
            seats.append(root.sprite(Art.light, Art.gold, 224, 65, 4))
            reactions.append(root.sprite(Art.star, Art.cream, 65, 65, 34))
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
        thought.texture = Self.cloud
        thought.size = CGSize(width: 192, height: 176)
        thought.zPosition = 58
        icon.position = CGPoint(x: 0, y: 14)
        icon.zPosition = 1
        thought.addChild(icon)
        target.texture = Art.light
        target.color = Art.gold
        target.colorBlendFactor = 1
        target.blendMode = .add
        target.size = CGSize(width: 325, height: 154)
        target.zPosition = 9
        ghost.zPosition = 41
        ghost.color = Art.spray
        ghost.colorBlendFactor = 0.30
        for node in [thread, join, target, ghost, thought] { root.addChild(node) }
        reset()
    }

    func reset() {
        for node in seats + reactions + tracks + [thread, join, target, ghost, thought] {
            node.isHidden = true
        }
        concernSeat = nil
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
            let reaction = reactions[index]
            guard let id = bus.seating.seat(of: p.who), !p.body.isHidden else {
                seat.isHidden = true
                reaction.isHidden = true
                continue
            }
            let mood = Mood(room, p.who)
            let moving = lift?.rider == p.who || bus.swaps.contains { $0.move.touches(p.who) }
            posture(p, mood: mood, t: t, reduced: reduced || moving)
            let troubled = mood == .upset || mood == .uneasy
            let emphasis = hint?.from == id.raw ? accent : 0
            seat.isHidden = moving
            seat.position = cabin.feet(id).adding(0, -3)
            seat.texture = troubled ? Self.ring : Self.solid
            seat.color = troubled ? Self.violet : Art.gold
            seat.alpha = troubled ? 0.70 + pulse * 0.29 : 0.73
            seat.setScale(troubled ? 0.96 + pulse * 0.05 + emphasis * 0.15 : 1)
            reaction.isHidden = moving || cabin.peekRider != nil || mood == .content
            if reaction.isHidden { continue }
            let side: CGFloat = p.body.position.x < Art.center.x ? -1 : 1
            reaction.position = p.body.position.adding(side * p.height * 0.36, p.height * 0.76 + pulse * 8)
            if let reason = room.concern(p.who) {
                reaction.texture = Self.emote(reason)
                reaction.colorBlendFactor = 0
                reaction.setScale((mood == .upset ? 1 : 0.83) + emphasis * 0.5)
                reaction.alpha = mood == .upset ? 1 : 0.85
            } else {
                reaction.texture = Art.star
                reaction.color = Art.cream
                reaction.colorBlendFactor = 1
                let glint = reduced ? 0.5 : max(0, sin(2.6 * t + CGFloat(index)))
                reaction.alpha = glint
                reaction.setScale(0.33 + glint * 0.36)
            }
        }
        tether(room, cabin: cabin, show: lift == nil && bus.swaps.isEmpty, pulse: pulse)
        peek(bus, cabin: cabin)
        for track in tracks { track.isHidden = true }
        target.isHidden = true
        ghost.isHidden = true
        guard let hint, hint.level >= 2, bus.graph.contains(SeatID(hint.from)),
            bus.graph.contains(SeatID(hint.to)), let who = bus.seating.occupant(SeatID(hint.from))
        else { return }
        let from = cabin.head(SeatID(hint.from))
        let to = cabin.feet(SeatID(hint.to))
        let end = to.adding(0, 20)
        let length = from.distance(to: end)
        let count = min(tracks.count, max(2, Int(length / 75)))
        let phase = (t * 0.66).truncatingRemainder(dividingBy: 1)
        for i in 0..<count {
            let paw = tracks[i]
            let f = CGFloat(i + 1) / CGFloat(count + 1)
            let angle = atan2(end.y - from.y + 90 * .pi * cos(f * .pi), end.x - from.x)
            let step: CGFloat = i.isMultiple(of: 2) ? 10 : -10
            paw.isHidden = false
            paw.position = from.mixed(end, f).adding(
                -sin(angle) * step, sin(f * .pi) * 90 + cos(angle) * step)
            paw.zRotation = angle - .pi / 2
            let beat = reduced ? 0.65 : max(0, 1 - 4 * abs(f - phase))
            paw.alpha = 0.63 + beat * 0.37
            paw.setScale(0.77 + beat * 0.40)
        }
        if hint.level >= 3 {
            target.isHidden = false
            target.alpha = 0.62 + 0.24 * pulse
            target.position = to
            ghost.isHidden = false
            let rider = cabin.passenger(who)
            ghost.texture = rider.smiles.texture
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
        thread.isHidden = true
        join.isHidden = true
        guard show, cabin.peekRider == nil,
            let first = room.seating.seat(of: .duckling), let second = room.seating.seat(of: .parentDuck),
            room.rules(.duckling).contains(where: { $0.preference == .near(.parentDuck) })
                || room.rules(.parentDuck).contains(where: { $0.preference == .near(.duckling) })
        else { return }
        let close = room.satisfied(.near(.parentDuck), for: .duckling)
        let a = cabin.head(first)
        let b = cabin.head(second)
        let center = a.mixed(b, 0.5)
        let distance = a.distance(to: b)
        thread.position = center
        thread.size = CGSize(width: distance, height: 14)
        thread.zRotation = atan2(b.y - a.y, b.x - a.x)
        thread.alpha = close ? 0.87 : 0.52 + 0.22 * pulse
        thread.isHidden = false
        // A long line can cross another animal. Keep the knot behind its face.
        join.zPosition = distance > 415 ? 8.5 : 33
        join.texture = close ? Self.paired : Self.apart
        join.position = center
        join.setScale(0.93 + pulse * 0.15)
        join.isHidden = false
    }

    private func peek(_ bus: State, cabin: Cabin) {
        thought.isHidden = true
        guard let index = cabin.peekRider, let who = Species(rawValue: index),
            bus.seating.seat(of: who) != nil,
            let wish = bus.concern(who) ?? bus.rules(who).first?.preference
        else { return }
        let p = cabin.passenger(who)
        if case .near(let friend) = wish {
            icon.texture = cabin.passenger(friend).smiles.texture
            icon.size = CGSize(width: 131, height: 131)
        } else {
            icon.texture = Self.preference(wish)
            icon.size = CGSize(width: 110, height: 110)
        }
        let root = cabin.root
        let scale = max(0.05, root.xScale / (root.scene?.camera?.xScale ?? 1))
        thought.setScale(min(1.5, max(0.61, 54 / (scale * 192))))
        let inset = 98 * thought.xScale
        var anchor = p.body.position.adding(0, p.height + inset * 0.72)
        if let scene = root.scene, let view = scene.view {
            let bounds = view.bounds.inset(by: view.safeAreaInsets)
            let lo = root.convert(
                scene.convertPoint(fromView: CGPoint(x: bounds.minX, y: bounds.maxY)), from: scene)
            let hi = root.convert(
                scene.convertPoint(fromView: CGPoint(x: bounds.maxX, y: bounds.minY)), from: scene)
            if anchor.y + inset > hi.y {
                anchor.x += p.body.position.x < (lo.x + hi.x) / 2 ? inset * 2 : -inset * 2
            }
            anchor.x = min(hi.x - inset, max(lo.x + inset, anchor.x))
            anchor.y = min(hi.y - inset, max(lo.y + inset, anchor.y))
        }
        thought.position = anchor
        thought.isHidden = false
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

    static let cloud = Art.make(CGSize(width: 288, height: 264)) { c in
        c.setShadow(
            offset: CGSize(width: 0, height: 6), blur: 7, color: Art.shadow.withAlphaComponent(0.38).cgColor)
        c.setFillColor(Art.teal.cgColor)
        c.fillEllipse(in: CGRect(x: 14, y: 5, width: 260, height: 207))
        c.setShadow(offset: .zero, blur: 0, color: nil)
        c.setFillColor(Art.ivory.cgColor)
        c.fillEllipse(in: CGRect(x: 20, y: 11, width: 248, height: 195))
        for (x, y, d) in [(108, 194, 40), (147, 232, 21)] {
            c.setFillColor(Art.teal.cgColor)
            c.fillEllipse(in: CGRect(x: x, y: y, width: d, height: d))
            c.setFillColor(Art.ivory.cgColor)
            c.fillEllipse(in: CGRect(x: x + 4, y: y + 4, width: d - 8, height: d - 8))
        }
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
    static let wisps = symbol("wind", leaf, rim: true)
    static let waves = symbol("waveform", Art.spray, rim: true)
    static let glare = symbol("sun.max.fill", Art.gold, rim: true)
    static let quiet = symbol("speaker.slash.fill", Art.teal)
    static let music = symbol("music.note", Art.teal)
    static let alone = symbol("leaf.fill", Art.teal)
    static let near = symbol("heart.fill", Art.coral)
    static let open = symbol("sun.max.fill", Art.teal)
    static let window = symbol("square.split.2x2.fill", Art.teal)
    static let view = symbol("eye.fill", Art.teal)
    static let forward = symbol("arrow.right", Art.teal)
    static let fresh = symbol("wind", Art.teal)
    static let shelter = symbol("umbrella.fill", Art.teal)
    static let nature = symbol("leaf.fill", Art.teal)
    static let water = symbol("water.waves", Art.teal)
    static let city = symbol("building.2.fill", Art.teal)
    static let theater = symbol("film.fill", Art.teal)

    static func emote(_ wish: Preference) -> SKTexture {
        switch wish.family {
        case .smell: return wisps
        case .noise: return waves
        case .view: return glare
        case .proximity: return apart
        }
    }

    static func preference(_ wish: Preference) -> SKTexture {
        switch wish {
        case .quiet: return quiet
        case .likesNoise: return music
        case .alone: return alone
        case .near, .company, .nearGroup: return near
        case .openView: return open
        case .window: return window
        case .sightline, .clearSightline: return view
        case .faceTravel: return forward
        case .bakery: return ScenicArt.bakery
        case .freshAir: return fresh
        case .sheltered: return shelter
        case .scenery(let landscape):
            switch landscape {
            case .water: return water
            case .nature: return nature
            case .screen: return theater
            case .stage: return music
            case .landmark, .street: return city
            case .tunnel, .wall: return view
            }
        }
    }
}
