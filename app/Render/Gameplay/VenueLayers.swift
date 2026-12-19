import SpriteKit
import UIKit

/// Interior nodes are clipped to the camera's playfield. The muted exterior
/// continues behind all four margins with exactly the same world transform.
final class VenueLayers {
    private let stage: StageDefinition
    private let room: SKNode
    private let atlas: VenueAtlas
    private let exterior: SKNode
    private let horizon = SKSpriteNode(color: .lightGray, size: CGSize(width: 7800, height: 6000))
    private let front = SKSpriteNode()
    private let shadow = SKSpriteNode()
    private let marker = SKSpriteNode()
    private let cue = SKSpriteNode()
    private let warningLight = SKSpriteNode(texture: Art.light)
    private var doors: [SKSpriteNode] = []
    private var shafts: [(Side, SKSpriteNode)] = []
    private var lines: [(Cushion, SKSpriteNode)] = []
    private var wisps: [SKSpriteNode] = []
    private var cart: SKSpriteNode?
    private var props: [LocalCue] = []
    private var tiles: [SKSpriteNode] = []
    private var middle: [SKSpriteNode] = []
    private var foreground: [SKSpriteNode] = []
    private var sky: [SKSpriteNode] = []
    private var walkers: [SKSpriteNode] = []
    private var cueSince: Int?
    private var launchTime: CGFloat?
    private var introTravel: CGFloat = 0
    private var lastStreet: (width: CGFloat, ride: CGFloat, drift: CGFloat)?
    private var litSeats: Seating?
    private var venue: Venue { stage.venue }
    private var moving: Bool { venue == .bus || venue == .ferry }

    init(in room: SKNode, exterior: SKNode, stage: StageDefinition) {
        self.stage = stage
        self.room = room
        self.exterior = exterior
        atlas = Cutaway.atlas(for: stage)
        horizon.position = Art.planCenter
        add(horizon, depth: -90)
        for _ in 0..<9 {
            let tile = SKSpriteNode(texture: atlas.textureNamed("pavement"))
            tile.size = CGSize(width: 961, height: 2100)
            add(tile, depth: -81)
            tiles.append(tile)
        }
        shadow.texture = Art.light
        shadow.color = Art.shadow
        shadow.colorBlendFactor = 1
        shadow.alpha = 0.86
        shadow.size = CGSize(width: 2180, height: 1390)
        shadow.position = Art.planCenter.adding(44, -42)
        add(shadow, depth: -12)
        let shell = SKSpriteNode(texture: atlas.textureNamed("shellBack"))
        shell.position = Art.planCenter
        shell.size = Art.planSize
        add(shell, depth: -9)
        // Take one immutable ledger snapshot on entry. A new stamp appears
        // on its postcard first and travels into the next room with the cast.
        if stage.layout != nil && Thread.isMainThread {
            let carried = MainActor.assumeIsolated { StoryLedger.carried }
            KeepsakeRail(venue).install(carried, in: room)
        }
        front.texture = atlas.textureNamed("shellFront")
        front.position = Art.planCenter
        front.size = Art.planSize
        add(front, depth: 18)
        if venue == .bus, let entry = stage.layout?.doors.first?.paintingBounds {
            for d: CGFloat in [-1, 1] {
                let door = SKSpriteNode(texture: ScenicArt.foldedDoor)
                door.size = CGSize(width: entry.width / 2, height: entry.height * 0.67)
                door.anchorPoint = CGPoint(x: d < 0 ? 0 : 1, y: 0)
                door.position = CGPoint(x: entry.midX + d * entry.width / 2, y: 0)
                add(door, depth: -2)
                doors.append(door)
            }
        }
        for pane in stage.layout?.windows ?? [] {
            let b = pane.paintingBounds
            let far = b.midY < Art.planCenter.y
            let ray = SKSpriteNode(texture: ScenicArt.shaft)
            ray.size = CGSize(width: b.width * 1.5, height: 451)
            ray.anchorPoint = CGPoint(x: 0.35, y: 1)
            ray.position = CGPoint(x: b.midX, y: Art.planSize.height - b.midY)
            ray.yScale = far ? 1 : -1
            ray.blendMode = .add
            add(ray, depth: -1)
            shafts.append((far ? .left : .right, ray))
        }
        for _ in 0..<7 {
            let wisp = room.sprite(Art.feather, Art.ivory, 76, 23, 2)
            wisps.append(wisp)
        }
        if venue == .cafe {
            let vendor = SKSpriteNode(texture: ScenicArt.bakery)
            vendor.size = CGSize(width: 238, height: 179)
            vendor.position = CGPoint(x: 206, y: 418)
            add(vendor, depth: -3)
            cart = vendor
        }
        for i in 0..<7 {
            let sprite = SKSpriteNode(texture: midTexture(i))
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.size = CGSize(width: 276, height: 207)
            sprite.alpha = 0.47
            add(sprite, depth: -65)
            middle.append(sprite)
        }
        for _ in 0..<6 {
            let near = SKSpriteNode(
                texture: venue == .ferry || venue == .concert ? Art.feather : ScenicArt.flowers)
            near.size = CGSize(width: 343, height: venue == .ferry || venue == .concert ? 32 : 117)
            near.alpha = 0.38
            add(near, depth: -57)
            foreground.append(near)
        }
        if venue != .ferry && venue != .concert {
            for _ in 0..<2 {
                let mouse = SKSpriteNode(texture: atlas.textureNamed("mouse"))
                mouse.size = CGSize(width: 112, height: 140)
                mouse.alpha = 0.59
                add(mouse, depth: -60)
                walkers.append(mouse)
            }
        }
        let night = venue == .concert || venue == .theater
        for i in 0..<(night ? 11 : 3) {
            let light = SKSpriteNode(texture: night ? Prewarm.lantern : ScenicArt.bird)
            let size = CGFloat(57 + 8 * (i % 4))
            light.size = CGSize(width: size, height: size * (night ? 1.5 : 0.38))
            if !night {
                light.color = Art.teal
                light.colorBlendFactor = 1
            }
            add(light, depth: -52)
            sky.append(light)
        }
        marker.size = CGSize(width: 239, height: 179)
        marker.alpha = 0.74
        add(marker, depth: -55)
        warningLight.size = CGSize(width: 646, height: 603)
        warningLight.blendMode = .add
        warningLight.colorBlendFactor = 1
        add(warningLight, depth: -48)
        cue.size = CGSize(width: 267, height: 200)
        add(cue, depth: -46)
    }

    private func add(_ sprite: SKSpriteNode, depth: CGFloat) {
        sprite.zPosition = depth
        (depth < -9 ? exterior : room).addChild(sprite)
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

    private var seatNodes = [SKSpriteNode]()
    var seatCount: Int { seatNodes.filter { $0.parent != nil && !$0.isHidden }.count }

    private let dipMotion = SKAction.sequence([
        .scaleY(to: 0.91, duration: 0.045), .scaleY(to: 1, duration: 0.075),
    ])

    func dip(_ slot: SeatID) {
        guard seatNodes.indices.contains(slot.raw) else { return }
        seatNodes[slot.raw].run(dipMotion, withKey: "dip")
    }

    func seat(_ seat: Cushion, at point: CGPoint, scale: CGFloat) {
        let center = point.adding(0, 74)
        let node = SKSpriteNode(texture: atlas.textureNamed(seat.side != .none ? "seat" : "bench"))
        node.name = "seat.slot.\(seatNodes.count)"
        seatNodes.append(node)
        node.size = CGSize(width: 262 * scale, height: 223 * scale)
        node.position = center
        switch venue {
        case .bus, .ferry:
            node.zRotation = seat.tags.contains("reverse") ? .pi : 0
        case .cafe, .wedding:
            let tables = stage.layout?.tables.map { $0.paintingBounds } ?? []
            let centers = tables.map { CGPoint(x: $0.midX, y: Art.planSize.height - $0.midY) }
            if let table = centers.min(by: { center.distance(to: $0) < center.distance(to: $1) }) {
                node.zRotation = atan2(table.y - center.y, table.x - center.x)
            }
        case .theater, .concert:
            node.zRotation = .pi / 2
            let beam = SKSpriteNode(texture: ScenicArt.sightline)
            beam.anchorPoint = CGPoint(x: 0.5, y: 0)
            beam.position = center
            beam.size = CGSize(width: 192, height: max(90, CGFloat(seat.y) - 139))
            beam.colorBlendFactor = 1
            add(beam, depth: -7)
            lines.append((seat, beam))
            litSeats = nil
        }
        add(node, depth: -5)
        for tag in seat.tags {
            if let local = LocalCue(seat: seat, tag: tag, point: center, in: room, stage: stage) {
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
        let center = Art.planCenter.x
        let route = Passage(
            tick: bus.tick, offset: bus.scenicOffset, warningAt: bus.upcoming?.at, reduced: reduced)
        let elapsed = reduced ? 0 : CGFloat(bus.tick) / CGFloat(Ride.hz)
        let (seconds, braking) = travel(elapsed)
        if launchTime == nil { launchTime = time }
        let sceneryTime = reduced ? 0 : time - (launchTime ?? time)
        if bus.tick == 0 && !reduced { introTravel = min(1.1, sceneryTime) }
        let ride = reduced ? 0 : seconds + introTravel
        let t = moving ? ride : sceneryTime
        let drift = moving ? route.horizon : 0
        horizon.color = venue == .concert || venue == .theater ? .darkGray : .lightGray
        front.alpha = opacity
        // Fixed rooms keep these layers still after the entrance. Camera zoom
        // changes culling even when the street itself has not moved.
        if lastStreet?.width != width || lastStreet?.ride != ride || lastStreet?.drift != drift {
            lastStreet = (width, ride, drift)
            let distance = ride * 154
            for (i, tile) in tiles.enumerated() {
                let offset = CGFloat(i - 4) * 960 - distance.truncatingRemainder(dividingBy: 960)
                tile.position = CGPoint(x: center + offset, y: Art.planCenter.y)
                tile.isHidden = abs(offset) > width / 2 + 600
            }
            for (i, sprite) in middle.enumerated() {
                let u = CGFloat(i - 3) * 963 - (ride * 52).truncatingRemainder(dividingBy: 963)
                sprite.position = CGPoint(x: center + u + 330 + drift, y: 1278 + CGFloat(i % 2) * 35)
                sprite.isHidden = abs(u + 330) > width / 2 + 315
            }
            for (i, plant) in foreground.enumerated() {
                let offset =
                    CGFloat(i - 3) * 1410 + 893 - (distance * 1.25).truncatingRemainder(dividingBy: 1410)
                plant.position = CGPoint(x: center + offset, y: -147 - CGFloat(i % 2) * 45)
                plant.isHidden = abs(offset) > width / 2 + 245
            }
        }
        for (i, walker) in walkers.enumerated() {
            let x = (t * 62 + 312 + CGFloat(i) * 2331).truncatingRemainder(dividingBy: 4830) - 2415
            walker.position = CGPoint(x: center + x, y: 1408 + 5 * abs(sin(t * 5)))
            walker.isHidden = abs(x) > width / 2 + 100
        }
        for (i, lamp) in sky.enumerated() {
            let n = CGFloat(i)
            if venue == .concert || venue == .theater {
                let phase = (n * 0.382 + sceneryTime * 0.054).truncatingRemainder(dividingBy: 1)
                lamp.position = CGPoint(x: center + (n - 5) * 305 + sin(n + t) * 21, y: 1072 + phase * 655)
                lamp.alpha = 0.72 * sin(phase * .pi)
            } else {
                let f = (t * 0.043 + 0.72).truncatingRemainder(dividingBy: 1)
                lamp.position = CGPoint(x: center + (f - 0.5) * 4380 - n * 89, y: 1534 - n * 36)
                lamp.yScale = 0.76 + sin(t * 4 + n) * 0.44
            }
        }
        let stop = bus.warning?.isTransit == true
        marker.texture =
            stop ? ScenicArt.shelter : ScenicArt.binding(bus.exterior.cue, for: bus.exterior.scenery)
        let far = bus.exterior.side != .right && !stop
        let driftX = moving ? (ride * 103).truncatingRemainder(dividingBy: 2560) : 0
        marker.position = CGPoint(x: stop ? 1614 - braking : 1839 - driftX, y: far ? 1337 : -108)
        marker.isHidden = !stop && (venue == .theater || venue == .concert || bus.upcomingCue != nil)
        displayWarning(bus, route: route, reduced: reduced, width: width)
        illuminate(bus, t: t, reduced: reduced)
        for prop in props { prop.draw(at: reduced ? 0 : t) }
    }

    private func illuminate(_ bus: State, t: CGFloat, reduced: Bool) {
        let lit = bus.litWindow.map { $0 == 0 ? Side.left : .right } ?? bus.exterior.side
        let dark = bus.exterior.scenery == .wall || bus.exterior.scenery == .tunnel
        let preview = ArrivalFeedback.nextView(bus)
        for (side, ray) in shafts {
            let bright = lit == .both || lit == side
            if let preview, preview.side == side || preview.side == .both || preview.side == .front {
                // The future windows pulse in place. Current wish badges
                // and valid seat rims change only on the real scenery tick.
                let remaining = CGFloat(preview.at - bus.tick) / CGFloat(Ride.hz)
                ray.isHidden = false
                ray.alpha = reduced ? 0.48 : 0.43 + 0.27 * cos(remaining * 3 * .pi)
                ray.zRotation = 0
            } else {
                let hidden = venue == .theater || venue == .concert || (dark && lit == side)
                if ray.isHidden != hidden { ray.isHidden = hidden }
                guard !hidden else { continue }
                ray.alpha = bright ? (bus.litWindow == nil ? 0.19 : 0.44) : 0.017
                ray.zRotation = sin(t * 0.45) * 0.058
            }
        }
        // Seat tags and twists belong to this room. Only a change to the
        // occupants can alter which sightlines are blocked.
        if !lines.isEmpty && litSeats != bus.seating {
            litSeats = bus.seating
            for (seat, beam) in lines {
                let tall = seat.front.flatMap { bus.seating.occupant(SeatID($0)) }
                let blocked =
                    tall == .dog || (tall == .parentDuck && stage.twists.contains("tall"))
                    || seat.tags.contains("pillar")
                beam.color = blocked ? Art.coral : Art.cream
                beam.alpha = blocked ? 0.48 : 0.085
            }
        }
        if !doors.isEmpty {
            var open: CGFloat = 0
            for stop in stage.events where stop.change.isTransit {
                let age = CGFloat(bus.tick - stop.at) / CGFloat(Ride.hz)
                if age > -0.27 && age < 1.42 {
                    open = reduced ? 1 : max(0, min(1, 1 + age / 0.27, (1.42 - age) / 0.27))
                }
            }
            for door in doors { door.xScale = 1 - open * 0.94 }
        }
        let market = bus.exterior.cue == .bakery || bus.exterior.cue == .fishmarket
        let spray = venue == .ferry && !market
        let kitchen = venue == .cafe && stage.twists.contains("scent")
        let far = bus.exterior.side != .right
        for (i, wisp) in wisps.enumerated() {
            wisp.isHidden = !(market || spray || kitchen)
            if wisp.isHidden { continue }
            let phase = (CGFloat(i) * 0.319 + t * 0.41).truncatingRemainder(dividingBy: 1)
            let wave = sin(phase * .pi)
            wisp.color = market && bus.exterior.cue == .fishmarket || spray ? Art.spray : Art.cream
            wisp.alpha = wave * 0.81
            if kitchen, let cart {
                wisp.position = cart.position.adding(100 + phase * 211, wave * 22 + CGFloat(i) * 16)
                wisp.zRotation = 0.2 * wave
            } else {
                let x = 124 + CGFloat(i) * 241 + 59 * wave
                wisp.position = CGPoint(x: x, y: far ? 1180 - 314 * phase : 20 + 314 * phase)
                wisp.zRotation = (far ? -1 : 1) * (0.39 + wave * 0.58)
            }
        }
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
        cue.position = CGPoint(x: Art.planCenter.x + side * x, y: left ? 1310 : -101)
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
        sign = origin.x < Art.planCenter.x ? -1 : 1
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
                    texture: ScenicArt.pillar, color: .white, size: CGSize(width: 91, height: 131))
                node.zPosition = 3
                node.position = origin.adding(0, 187)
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
                node.position = origin.adding(sign * (82 + 33 * f), 27 + f * 99)
                node.zRotation = 0.19 * cos(f * 6)
            case .breeze:
                node.position = origin.adding(sign * (130 - 57 * f), 56 + 9 * wave)
                node.zRotation = -0.38 * sign
            case .reverse:
                node.position = origin.adding(sign * 86, 41 - f * 84)
                node.zRotation = -2.25
            case .kitchen:
                node.position = origin.adding(sign * (72 + 29 * wave), 11 + 105 * f)
                node.setScale(0.75 + f * 0.5)
                node.alpha *= 0.7
            case .pillar: break
            }
        }
    }
}
