import SpriteKit
import UIKit

/// All travel, previews and lighting advance with the simulation. The painting
/// supplies the horizon and frame. Moving layers sit behind the cast.
final class VenueLayers {
    private let venue: Venue
    private let glass = SKCropNode()
    private var panorama: SKSpriteNode?
    private let highlight = SKSpriteNode(texture: Art.light)
    private let nextGlow = SKSpriteNode(texture: Art.light)
    private let scene = SKSpriteNode(texture: ScenicArt.sail)
    private let preview = SKSpriteNode(texture: ScenicArt.sail)
    private var gulls: [SKSpriteNode] = []
    private var sparks: [SKSpriteNode] = []
    private var rays: [SKSpriteNode] = []
    private var props: [LocalCue] = []
    private var lanterns: [SKSpriteNode] = []

    init(in room: SKNode, stage: StageDefinition, painting: SKTexture?) {
        venue = stage.venue
        let mask = SKSpriteNode(texture: Self.mask(venue), color: .white, size: Art.size)
        mask.position = Art.center
        glass.maskNode = mask
        glass.zPosition = -3
        room.addChild(glass)
        if venue == .ferry || venue == .theater {
            // Overscan just the projected picture or waterline. The arches,
            // lamps, rail and seat backing hold still in the full-size artwork.
            let plate = SKSpriteNode(texture: painting, color: .white, size: Art.size)
            plate.anchorPoint = CGPoint(x: 0.5, y: 675 / Art.size.height)
            plate.setScale(venue == .ferry ? 1.16 : 1.13)
            plate.zPosition = -1
            glass.addChild(plate)
            panorama = plate
        }
        for (i, source) in [highlight, nextGlow].enumerated() {
            source.zPosition = CGFloat(i)
            source.colorBlendFactor = 1
            source.size = CGSize(width: 730, height: 460)
            source.blendMode = .add
            glass.addChild(source)
        }
        if venue != .theater && venue != .concert {
            for (i, sprite) in [scene, preview].enumerated() {
                glass.addChild(sprite)
                sprite.zPosition = 2 + CGFloat(i)
                sprite.size = CGSize(width: 142, height: 107)
            }
            for _ in 0..<4 {
                let bird = glass.sprite(ScenicArt.bird, venue == .ferry ? Art.ivory : Art.teal, 28, 12, 4)
                gulls.append(bird)
            }
        }
        for i in 0..<24 {
            let texture: SKTexture =
                venue == .wedding ? Art.feather : (i.isMultiple(of: 3) ? Art.star : Art.light)
            let color = [Art.cream, Art.gold, Art.rose, Art.lilac][i % 4]
            let spark = glass.sprite(texture, color, 27, 23, 5)
            if venue != .wedding { spark.blendMode = .add }
            sparks.append(spark)
        }
        if venue == .concert || venue == .theater {
            for i in 0..<4 {
                let ray = room.sprite(Art.light, i.isMultiple(of: 2) ? Art.rose : Art.spray, 171, 775, -1)
                ray.blendMode = .add
                ray.anchorPoint = CGPoint(x: 0.5, y: 0.9)
                rays.append(ray)
            }
        }
        if venue == .concert {
            let paper = Art.load("Lantern", "Assets/Props")
            for i in 0..<6 {
                let lamp = SKSpriteNode(texture: paper, color: .white, size: CGSize(width: 47, height: 70))
                lamp.zPosition = 6 + CGFloat(i)
                glass.addChild(lamp)
                lanterns.append(lamp)
            }
        }
        for seat in stage.graph.seats {
            for tag in seat.tags {
                if let cue = LocalCue(seat: seat, tag: tag, in: room, stage: stage) { props.append(cue) }
            }
        }
    }

    /// Mask in source pixel coordinates. The stage lights sit over the curtains,
    /// while the projections, glints and distant boats stay inside the opening.
    private static func mask(_ venue: Venue) -> SKTexture {
        Art.make(Art.size) { c in
            c.setFillColor(UIColor.white.cgColor)
            switch venue {
            case .cafe: c.fill(CGRect(x: 391, y: 103, width: 1079, height: 146))
            case .theater:
                c.move(to: CGPoint(x: 415, y: 160))
                c.addQuadCurve(to: CGPoint(x: 487, y: 68), control: CGPoint(x: 425, y: 68))
                c.addLine(to: CGPoint(x: 1366, y: 68))
                c.addQuadCurve(to: CGPoint(x: 1437, y: 170), control: CGPoint(x: 1411, y: 73))
                c.addLine(to: CGPoint(x: 1437, y: 250))
                c.addQuadCurve(to: CGPoint(x: 1404, y: 280), control: CGPoint(x: 1437, y: 280))
                c.addLine(to: CGPoint(x: 440, y: 280))
                c.addQuadCurve(to: CGPoint(x: 414, y: 253), control: CGPoint(x: 414, y: 279))
                c.fillPath()
            case .wedding: c.fill(CGRect(x: 0, y: 0, width: 1849, height: 388))
            case .ferry:
                c.move(to: CGPoint(x: 231, y: 143))
                c.addQuadCurve(to: CGPoint(x: 297, y: 83), control: CGPoint(x: 239, y: 104))
                c.addLine(to: CGPoint(x: 383, y: 78))
                for x in [440, 732, 1115, 1408] {
                    c.addLine(to: CGPoint(x: x - 43, y: 93))
                    c.addQuadCurve(to: CGPoint(x: x + 43, y: 93), control: CGPoint(x: x, y: 110))
                }
                c.addLine(to: CGPoint(x: 1539, y: 79))
                c.addQuadCurve(to: CGPoint(x: 1618, y: 135), control: CGPoint(x: 1612, y: 100))
                c.addLine(to: CGPoint(x: 1618, y: 269))
                c.addLine(to: CGPoint(x: 231, y: 269))
                c.fillPath()
            case .concert: c.fill(CGRect(x: 0, y: 0, width: 1849, height: 298))
            case .bus: break
            }
        }
    }

    func draw(_ bus: State, light: WindowLight, reduced: Bool) {
        let route = Passage(
            tick: bus.tick, offset: bus.scenicOffset, warningAt: bus.upcoming?.at, reduced: reduced)
        let t = route.time
        if let plate = panorama {
            let ferry = venue == .ferry
            let offset: CGFloat = ferry ? -route.horizon * 0.83 : 31 * sin(t * 0.11)
            plate.position = CGPoint(x: Art.center.x + offset, y: 675 + (ferry ? 2 * sin(t) : 0))
            plate.color = light.tint
            plate.colorBlendFactor = 0.02 + light.strength * 0.45
        }
        let upcoming = bus.upcoming
        let segment = bus.exterior
        let beat = CGFloat(segment.light) / 100
        let current = axis(segment)
        let future = upcoming.map(axis) ?? current
        let warning = upcoming == nil ? 0 : route.lead
        highlight.position = CGPoint(x: current, y: 700)
        highlight.color = light.tint
        highlight.alpha = (0.11 + beat * 0.26) * (1 - warning * 0.63)
        nextGlow.position = CGPoint(x: future, y: 710)
        nextGlow.color = venue == .concert ? Art.rose : Art.ivory
        nextGlow.alpha = upcoming == nil ? 0 : 0.22 + warning * 0.22
        switch venue {
        case .cafe, .wedding, .ferry:
            show(segment, on: scene, route: route, incoming: false)
            scene.alpha = upcoming == nil ? 0.81 : 0.28
            preview.isHidden = upcoming == nil
            if let upcoming { show(upcoming, on: preview, route: route, incoming: true) }
            animateSky(route)
        case .theater, .concert:
            for (i, ray) in rays.enumerated() {
                let side: CGFloat = i < 2 ? -1 : 1
                let offset = CGFloat(i % 2)
                let x = Art.center.x + side * (448 + offset * 219)
                ray.position = CGPoint(x: x, y: 831)
                let target = current + warning * (future - current)
                ray.zRotation = (target - x) * 0.00085 + 0.24 * sin(t * 0.59 + CGFloat(i))
                ray.color = i.isMultiple(of: 2) ? light.tint : Art.spray
                let near = target == Art.center.x || (target - Art.center.x) * side > 0
                ray.alpha = (near ? 0.29 : 0.07) * (0.34 + 0.66 * beat)
            }
            animateLights(route, bus: bus)
        case .bus: break
        }
        for prop in props { prop.draw(at: t) }
    }

    private func axis(_ segment: Segment) -> CGFloat {
        switch segment.side {
        case .left: return venue == .cafe ? 654 : 526
        case .right: return Art.size.width - (venue == .cafe ? 654 : 526)
        default: return Art.center.x
        }
    }

    private func show(_ segment: Segment, on sprite: SKSpriteNode, route: Passage, incoming: Bool) {
        let scale = incoming ? route.previewSize : 1
        let coast = venue == .ferry
        let sail = segment.scenery == .water
        let drift = coast ? route.horizon * 1.15 : 0
        let bob: CGFloat = sail ? 4 * sin(route.time * 1.8) : 0
        let passing: CGFloat = sail ? 71 * sin(route.time * 0.18) : 0
        sprite.texture = ScenicArt.feature(segment.scenery)
        sprite.setScale(scale)
        sprite.zRotation = sail ? sin(route.time * 1.5) * 0.042 : 0
        let height: CGFloat = venue == .wedding ? 708 : 671
        sprite.position = CGPoint(x: axis(segment) - drift + passing, y: height + bob - (1 - scale) * 36)
    }

    private func animateSky(_ route: Passage) {
        let t = route.time
        let crossing = (t * 0.035).truncatingRemainder(dividingBy: 1)
        for (i, bird) in gulls.enumerated() {
            let index = CGFloat(i)
            bird.position = CGPoint(
                x: 1780 * crossing - index * 38, y: 752 - index * 12 + 16 * sin(t + index))
            bird.yScale = 0.65 + 0.59 * sin(t * 6 + index)
            bird.alpha = 0.78 * sin(.pi * crossing)
        }
        for (i, mote) in sparks.enumerated() {
            let n = CGFloat(i)
            let f = (t * (venue == .ferry ? 0.1 : 0.05) + n * 0.731).truncatingRemainder(dividingBy: 1)
            let wave = n * 13 + t * 2.15
            let x = CGFloat(i * 571 % 1756) + 46
            if venue == .wedding {
                mote.position = CGPoint(x: x + 80 * sin(5 * f), y: 862 - 376 * f)
                mote.zRotation = 4 * f + n
                mote.setScale(0.35 + 0.33 * f)
                mote.alpha = sin(f * .pi) * 0.76
            } else {
                let travel = venue == .ferry ? 1850 * (1 - f) : x + 8 * sin(wave)
                let line = venue == .ferry ? 587 : 606
                mote.position = CGPoint(x: travel, y: CGFloat(line + i * 29 % 37) + 4 * sin(wave))
                mote.xScale = 0.62 + 0.38 * sin(wave)
                mote.yScale = 0.19 + 0.04 * cos(wave)
                mote.alpha = sin(f * .pi) * (0.46 + 0.39 * sin(wave))
            }
        }
    }

    private func animateLights(_ route: Passage, bus: State) {
        let t = route.time
        let concert = venue == .concert
        let finale = concert && bus.phase + 1 == bus.stage.timeline.count
        for (i, lamp) in lanterns.enumerated() {
            lamp.isHidden = !finale
            if !finale { continue }
            let n = CGFloat(i)
            let f = (t * 0.13 + n * 0.39).truncatingRemainder(dividingBy: 1)
            lamp.position = CGPoint(x: 652 + n * 106 + sin(t * 0.88 + n) * 23, y: 590 + f * 286)
            lamp.alpha = 0.96 * sin(.pi * f)
            lamp.zRotation = 0.09 * sin(t * 1.4 + n)
            lamp.setScale(0.53 + 0.51 * f)
        }
        for (i, mote) in sparks.enumerated() {
            let n = CGFloat(i)
            let f = (t * 0.42 + CGFloat(i / 12) * 0.5).truncatingRemainder(dividingBy: 1)
            if finale {
                let angle = n * .pi / 6
                let x: CGFloat = i < 12 ? 408 : 1440
                let distance = 136 * (1 - (1 - f) * (1 - f))
                mote.position = CGPoint(
                    x: x + cos(angle) * distance, y: 731 + sin(angle) * distance - 73 * f * f)
                mote.alpha = (1 - f) * 0.97
                mote.setScale(0.85 + f)
            } else {
                let progress = (n * 0.57 + t * 0.085).truncatingRemainder(dividingBy: 1)
                let x = CGFloat(i * 571 % 1230) + 310
                mote.position = CGPoint(x: x + sin(n + t * 0.63) * 20, y: 608 + progress * 184)
                mote.alpha = (concert ? 0.91 : 0.48) * sin(progress * .pi)
                mote.setScale(0.33 + 0.24 * sin(n * 8 + t * 1.2))
            }
        }
    }
}

/// A tag on the graph creates the matching environmental source at the seat.
/// Touch regions remain entirely controlled by the graph, never by a prop.
private struct LocalCue {
    enum Kind { case music, breeze, kitchen, reverse, pillar, dance }
    let kind: Kind
    let origin: CGPoint
    let sign: CGFloat
    let accents: [SKSpriteNode]
    init?(seat: Cushion, tag: String, in room: SKNode, stage: StageDefinition) {
        switch tag {
        case "loud" where stage.twists.contains("speakers"): kind = .music
        case "draft"
        where stage.cast.contains(where: { rider in
            stage.profiles[rider.rawValue].contains { $0.preference == .sheltered }
        }): kind = .breeze
        case "kitchen" where stage.twists.contains("scent"): kind = .kitchen
        case "pillar": kind = .pillar
        case "dance" where stage.twists.contains("speakers"): kind = .dance
        case "reverse": kind = .reverse
        default: return nil
        }
        origin = CGPoint(x: CGFloat(seat.x), y: Art.size.height - CGFloat(seat.y))
        sign = origin.x < Art.center.x ? -1 : 1
        var nodes: [SKSpriteNode] = []
        for i in 0..<2 {
            switch kind {
            case .music: nodes.append(room.sprite(Art.note, i == 0 ? Art.cream : Art.rose, 35, 43, 19))
            case .dance: nodes.append(room.sprite(Art.star, i == 0 ? Art.gold : Art.rose, 36, 37, 19))
            case .breeze: nodes.append(room.sprite(Art.feather, Art.spray, 43, 20, 19))
            case .kitchen: nodes.append(room.sprite(Art.light, Art.cream, 64, 86, 19))
            case .reverse: nodes.append(room.sprite(Art.feather, Art.ivory, 34, 24, 19))
            case .pillar:
                if i > 0 { continue }
                let node = SKSpriteNode(
                    texture: ScenicArt.pillar, color: .white, size: CGSize(width: 62, height: 330))
                node.zPosition = 3
                node.position = origin.adding(sign * 87, 158)
                room.addChild(node)
                nodes.append(node)
            }
        }
        accents = nodes
    }
    func draw(at t: CGFloat) {
        guard kind != .pillar else { return }
        for (i, node) in accents.enumerated() {
            let f = (CGFloat(i) * 0.5 + 0.46 * t + origin.x * 0.001).truncatingRemainder(dividingBy: 1)
            let wave = sin(.pi * f)
            node.alpha = 0.84 * wave
            switch kind {
            case .music, .dance:
                node.position = origin.adding(sign * (72 + 45 * f), 105 + f * 138)
                node.zRotation = 0.19 * cos(f * 6)
            case .breeze:
                node.position = origin.adding(sign * (139 - 101 * f), 100 + 9 * wave)
                node.zRotation = -0.38 * sign
            case .reverse:
                node.position = origin.adding(sign * 78, 96 - f * 84)
                node.zRotation = -2.25
            case .kitchen:
                node.position = origin.adding(sign * (72 + 29 * wave), 62 + 165 * f)
                node.setScale(0.75 + f * 0.5)
                node.alpha *= 0.7
            case .pillar: break
            }
        }
    }
}
