import SpriteKit
import UIKit

/// The backdrops bleed into the unsafe area. The shelf, cushions, gestures
/// and performers all share the same local coordinate transform.
final class VenueLayers {
    private let stage: StageDefinition
    private let room: SKNode
    private let atlas: SKTextureAtlas
    private let horizon = SKSpriteNode()
    private let front = SKSpriteNode()
    private let shadow = SKSpriteNode()
    private let marker = SKSpriteNode()
    private let cue = SKSpriteNode()
    private let warningLight = SKSpriteNode(texture: Art.light)
    private let pane = SKSpriteNode(texture: ScenicArt.blockedPane)
    private let viewShade = SKSpriteNode(texture: ScenicArt.blockedPane)
    private var places: [CGPoint] = []
    private var props: [LocalCue] = []
    private var tiles: [SKSpriteNode] = []
    private var middle: [SKSpriteNode] = []
    private var foreground: [SKSpriteNode] = []
    private var sky: [SKSpriteNode] = []
    private var walkers: [SKSpriteNode] = []
    private var cueSince: Int?
    private var launchTime: CGFloat?
    private var introTravel: CGFloat = 0
    private var venue: Venue { stage.venue }
    private var moving: Bool { venue == .bus || venue == .ferry }

    init(in room: SKNode, stage: StageDefinition) {
        self.stage = stage
        self.room = room
        atlas = Cutaway.atlas(for: stage.venue)
        // These paintings contain no foreground characters or furniture.
        switch stage.venue {
        case .bus: horizon.texture = Art.load("bus", "Assets/Venues", "jpg")
        case .cafe: horizon.texture = Art.load("Stop0", "Assets/Story", "jpg")
        case .theater: horizon.texture = Art.load("Stop1", "Assets/Story", "jpg")
        case .wedding: horizon.texture = Art.load("Stop2", "Assets/Story", "jpg")
        case .ferry: horizon.texture = Art.load("Stop3", "Assets/Story", "jpg")
        case .concert:
            let panorama = Art.load("concert", "Assets/Venues", "jpg")
            horizon.texture = SKTexture(rect: CGRect(x: 0, y: 0.625, width: 1, height: 0.375), in: panorama)
        }
        horizon.anchorPoint = CGPoint(x: 0.5, y: 0)
        add(horizon, depth: -90)
        for _ in 0..<9 {
            let tile = SKSpriteNode(texture: atlas.textureNamed("pavement"))
            tile.anchorPoint = CGPoint(x: 0.5, y: 1)
            add(tile, depth: -81)
            tiles.append(tile)
        }
        shadow.texture = Art.light
        shadow.color = Art.shadow
        shadow.colorBlendFactor = 1
        shadow.alpha = 0.86
        shadow.size = CGSize(width: 2530, height: 335)
        shadow.position = CGPoint(x: Art.center.x, y: 51)
        add(shadow, depth: -12)
        let shell = SKSpriteNode(texture: atlas.textureNamed("shellBack"))
        shell.position = Art.center
        shell.size = Art.size
        add(shell, depth: -9)
        front.texture = atlas.textureNamed("shellFront")
        front.position = Art.center
        front.size = Art.size
        add(front, depth: 18)
        pane.size = CGSize(width: 272, height: 311)
        add(pane, depth: -2)
        viewShade.size = CGSize(width: 385, height: 290)
        add(viewShade, depth: -8)
        for i in 0..<7 {
            let sprite = SKSpriteNode(texture: midTexture(i))
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.size = CGSize(width: 353, height: 265)
            add(sprite, depth: -65)
            middle.append(sprite)
        }
        for _ in 0..<6 {
            let near = SKSpriteNode(
                texture: venue == .ferry || venue == .concert ? Art.feather : ScenicArt.flowers)
            near.size = CGSize(width: 343, height: venue == .ferry || venue == .concert ? 32 : 117)
            add(near, depth: 26)
            foreground.append(near)
        }
        if venue != .ferry && venue != .concert {
            for _ in 0..<2 {
                let mouse = SKSpriteNode(texture: atlas.textureNamed("mouse"))
                mouse.size = CGSize(width: 112, height: 140)
                add(mouse, depth: -60)
                walkers.append(mouse)
            }
        }
        let night = venue == .concert || venue == .theater
        for i in 0..<(night ? 11 : 3) {
            let light = SKSpriteNode(texture: night ? Art.load("Lantern", "Assets/Props") : ScenicArt.bird)
            let size = CGFloat(57 + 8 * (i % 4))
            light.size = CGSize(width: size, height: size * (night ? 1.5 : 0.38))
            if !night {
                light.color = Art.teal
                light.colorBlendFactor = 1
            }
            add(light, depth: -52)
            sky.append(light)
        }
        marker.size = CGSize(width: 370, height: 278)
        add(marker, depth: -55)
        warningLight.size = CGSize(width: 646, height: 603)
        warningLight.blendMode = .add
        warningLight.colorBlendFactor = 1
        add(warningLight, depth: -48)
        cue.size = CGSize(width: 355, height: 266)
        add(cue, depth: -46)
    }

    private func add(_ sprite: SKSpriteNode, depth: CGFloat) {
        sprite.zPosition = depth
        room.addChild(sprite)
    }

    private func midTexture(_ n: Int) -> SKTexture {
        switch venue {
        case .ferry, .concert: return n.isMultiple(of: 3) ? ScenicArt.beacon : ScenicArt.sail
        case .theater: return ScenicArt.roadside
        case .wedding: return ScenicArt.orchard
        case .cafe: return n.isMultiple(of: 2) ? ScenicArt.roadside : ScenicArt.bakery
        case .bus: return n.isMultiple(of: 3) ? ScenicArt.cottages : ScenicArt.orchard
        }
    }

    func seat(_ seat: Cushion, at point: CGPoint, scale: CGFloat) {
        places.append(point)
        let node = SKSpriteNode(texture: atlas.textureNamed(seat.row == 0 ? "seat" : "bench"))
        node.size = CGSize(width: 262 * scale, height: 223 * scale)
        node.anchorPoint = CGPoint(x: 0.5, y: 0.212)
        node.position = point
        add(node, depth: -5 + CGFloat(min(2, seat.row)))
        for tag in seat.tags {
            if let local = LocalCue(seat: seat, tag: tag, point: point, in: room, stage: stage) {
                props.append(local)
            }
        }
    }

    // Integrate a stop's approach and dwell in closed form. Jumping ahead or
    // resuming from a snapshot produces the same street and weight transfer.
    private func travel(_ t: CGFloat) -> (CGFloat, CGFloat) {
        guard moving else { return (0, 0) }
        var road = t
        var lean: CGFloat = 0
        for stop in stage.events where stop.change.isTransit {
            let delta = t - CGFloat(stop.at) / CGFloat(Ride.hz)
            let into = min(1, max(0, delta + 1))
            let out = min(1, max(0, delta - 1.5))
            road -= into * into * 0.5 + min(1.5, max(0, delta)) + out - out * out * 0.5
            if abs(delta) < 0.22 { lean = 23 * (1 - abs(delta) / 0.22) }
        }
        return (road, lean)
    }

    func draw(_ bus: State, light: WindowLight, reduced: Bool, opacity: CGFloat, time: CGFloat) {
        guard let scene = room.scene, let root = room.parent else { return }
        let factor = max(0.01, root.xScale / (scene.camera?.xScale ?? 1))
        let width = scene.size.width / factor
        let height = scene.size.height / factor
        let center = Art.center.x
        let route = Passage(
            tick: bus.tick, offset: bus.scenicOffset, warningAt: bus.upcoming?.at, reduced: reduced)
        let elapsed = reduced ? 0 : CGFloat(bus.tick) / CGFloat(Ride.hz)
        let (seconds, braking) = travel(elapsed)
        if launchTime == nil { launchTime = time }
        let sceneryTime = reduced ? 0 : time - (launchTime ?? time)
        if bus.tick == 0 && !reduced { introTravel = min(2.25, sceneryTime) }
        let ride = reduced ? 0 : seconds + introTravel
        let t = moving ? ride : sceneryTime
        let drift = moving ? route.horizon : 0
        let span = max(3420, width + 440)
        let high = max(1120, height * 0.60 + 412)
        horizon.position = CGPoint(x: center + drift, y: 260)
        horizon.size = CGSize(width: span, height: high)
        horizon.color = light.tint
        horizon.colorBlendFactor = 0.02 + light.strength * 0.55
        front.alpha = opacity
        let distance = ride * 154
        for (i, tile) in tiles.enumerated() {
            let offset = CGFloat(i - 4) * 960 - distance.truncatingRemainder(dividingBy: 960)
            tile.position = CGPoint(x: center + offset, y: 325)
            tile.size = CGSize(width: 961, height: max(640, height * 0.56))
            tile.isHidden = abs(offset) > width / 2 + 600
        }
        for (i, sprite) in middle.enumerated() {
            let u = CGFloat(i - 3) * 963 - (ride * 52).truncatingRemainder(dividingBy: 963)
            sprite.position = CGPoint(x: center + u + 330, y: 283 + CGFloat(i % 2) * 87)
            sprite.isHidden = abs(u + 330) > width / 2 + 255 || abs(u + 330) < 730
        }
        for (i, plant) in foreground.enumerated() {
            let offset = CGFloat(i - 3) * 1410 + 893 - (distance * 1.25).truncatingRemainder(dividingBy: 1410)
            plant.position = CGPoint(x: center + offset, y: -151 - CGFloat(i % 2) * 72)
            plant.isHidden = abs(offset) > width / 2 + 245
        }
        for (i, walker) in walkers.enumerated() {
            let x = (t * 62 + 312 + CGFloat(i) * 2331).truncatingRemainder(dividingBy: 4830) - 2415
            walker.position = CGPoint(x: center + x, y: 357 + 4 * abs(sin(t * 5)))
            walker.isHidden = abs(x) < 856 || abs(x) > width / 2 + 100
        }
        for (i, lamp) in sky.enumerated() {
            let n = CGFloat(i)
            if venue == .concert || venue == .theater {
                let phase = (n * 0.382 + sceneryTime * 0.054).truncatingRemainder(dividingBy: 1)
                lamp.position = CGPoint(x: center + (n - 5) * 305 + sin(n + t) * 21, y: 756 + phase * 655)
                lamp.alpha = sin(phase * .pi)
            } else {
                let f = (t * 0.043 + 0.72).truncatingRemainder(dividingBy: 1)
                lamp.position = CGPoint(x: center + (f - 0.5) * 4380 - n * 89, y: 1000 - n * 36)
                lamp.yScale = 0.76 + sin(t * 4 + n) * 0.44
            }
        }
        let stop = bus.warning?.isTransit == true
        marker.texture =
            stop ? ScenicArt.shelter : ScenicArt.binding(bus.exterior.cue, for: bus.exterior.scenery)
        let sign: CGFloat = bus.exterior.side == .left && !stop ? -1 : 1
        marker.position = CGPoint(x: center + sign * (1169 - braking), y: stop ? 257 : 633)
        marker.isHidden = !stop && (venue == .theater || venue == .concert || bus.upcomingCue != nil)
        displayWarning(bus, route: route, reduced: reduced, width: width)
        dimBlockedPane(bus)
        for prop in props { prop.draw(at: reduced ? 0 : t) }
    }

    private func displayWarning(_ bus: State, route: Passage, reduced: Bool, width: CGFloat) {
        guard let incoming = bus.upcomingCue else {
            cueSince = nil
            cue.isHidden = true
            warningLight.isHidden = true
            return
        }
        if cueSince == nil { cueSince = bus.tick }
        let ticks = CGFloat(bus.tick - (cueSince ?? bus.tick))
        let progress: CGFloat = reduced ? 1 : max(0, min(1, ticks / CGFloat(Ride.telegraphTicks)))
        let future = bus.upcoming ?? bus.exterior
        let left = bus.warning == .sunLeft || (bus.warning != .sunRight && future.side == .left)
        let side: CGFloat = left ? -1 : 1
        let edge = width * 0.5 + 132
        let x = centerDistance(edge: edge, progress: progress)
        cue.texture = ScenicArt.binding(incoming, for: future.scenery)
        cue.position = CGPoint(x: Art.center.x + side * x, y: 502 + progress * 163)
        cue.setScale(0.64 + progress * 0.36)
        cue.isHidden = false
        warningLight.position = cue.position
        warningLight.color = incoming == .tunnel ? Art.lilac : Art.gold
        warningLight.alpha = 0.41 + 0.14 * sin(route.time * 5)
        warningLight.isHidden = false
    }

    private func centerDistance(edge: CGFloat, progress: CGFloat) -> CGFloat {
        let end = min(1170, edge - 290)
        return end + (edge - end) * (1 - progress) * (1 - progress)
    }

    private func dimBlockedPane(_ bus: State) {
        pane.isHidden = true
        for who in stage.cast {
            guard let id = bus.seating.seat(of: who), let ahead = bus.graph[id].front,
                bus.seating.occupant(SeatID(ahead)) == .dog,
                bus.rules(who).contains(where: {
                    $0.preference == .sightline || $0.preference == .clearSightline
                })
            else { continue }
            pane.position = places[ahead].adding(0, 161)
            pane.isHidden = false
            break
        }
        viewShade.isHidden = bus.exterior.scenery != .wall && bus.exterior.scenery != .tunnel
        viewShade.position = CGPoint(x: bus.exterior.side == .left ? 220 : 1629, y: 625)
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
    init?(seat: Cushion, tag: String, point: CGPoint, in room: SKNode, stage: StageDefinition) {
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
        origin = point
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
