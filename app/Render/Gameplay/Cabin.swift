import SpriteKit
import UIKit

struct Lift {
    let rider: Species
    var position: CGPoint
    var target: SeatID?
}

/// All seats and animations use the same artwork coordinate system.
final class Cabin {
    let root = SKNode()
    let sky = SKNode()
    let signs = RiderSigns()
    private let backdrop = SKNode()
    private var door = Art.door
    private var pitch: CGFloat = 236
    var playFrame: CGRect { camera.playFrame }
    var footprint: CGRect {
        let width = unit * Art.planSize.width
        let height = unit * Art.planSize.height
        return CGRect(
            x: playFrame.midX - width / 2, y: playFrame.midY - height / 2, width: width, height: height)
    }
    func pan(to rider: Species, in room: State, reduced: Bool) {
        guard let seat = room.seating.seat(of: rider), centers.indices.contains(seat.raw) else { return }
        camera.pan(to: head(seat), root: root, reduced: reduced)
    }
    private(set) var ready = false
    let passengers = Species.allCases.map { Puppet($0) }
    private let scenery = SKNode()
    private let camera = DioramaCamera()
    private var world: VenueLayers?
    private let feel = RiderFeel()
    var peekRider: Int?
    var hint: (level: Int, from: Int, to: Int)?
    var zoom: CGFloat { camera.zoom }
    var shellAlpha: CGFloat { camera.opacity }
    var isEstablishing: Bool { camera.establishing }
    func establish(reduced: Bool) { camera.establish(reduced: reduced) }
    func skipEstablishing() { camera.skip() }
    func pinch(scale: CGFloat, at point: CGPoint, began: Bool) {
        camera.pinch(scale: scale, at: point, began: began, root: root)
    }
    func capture(zoom: CGFloat) { camera.capture(zoom: zoom) }
    private var plan: Int?
    private var cushions: [CGPoint] = []
    private var centers: [CGPoint] = []
    private var flecks = [SKSpriteNode]()
    private var nextFleck = 0
    private var pools = [SKSpriteNode]()
    private var locks = [SKSpriteNode]()
    private var footfalls = [Species: CGPoint]()
    private var momentum = [Species: CGVector]()
    private var landing = [Species: Int]()
    private var former = [Species: Location]()
    private var warmth: CGFloat = 0
    private let air = Air()
    private var glow: SKSpriteNode!
    private var reserve: SKSpriteNode!
    private var ribbon: [SKSpriteNode] = []
    private var endTick: CGFloat = 0
    private var shown = false
    private var unit: CGFloat = 1

    func install(in scene: SKScene) {
        camera.install(in: scene, root: root, backdrop: backdrop)
        root.addChild(sky)
        root.addChild(scenery)
        for p in passengers { root.addChild(p.body); root.addChild(p.base) }
        glow = root.sprite(Art.light, Art.gold, 2160, 1210, 60)
        glow.position = Art.planCenter
        glow.blendMode = .add
        reserve = root.sprite(Art.light, Art.cream, 220, 510, 2)
        reserve.position = Art.door
        reserve.blendMode = .add
        air.install(in: sky)
        feel.install(in: root)
        signs.install(in: root)
        for _ in 0..<42 {
            let fleck = root.sprite(Art.star, Art.gold, 30, 30, 51)
            fleck.alpha = 0
            flecks.append(fleck)
        }
        for _ in 0..<12 { ribbon.append(root.sprite(Art.star, Art.cream, 22, 22, 40)) }
        layout(scene.size)
        ready = true
    }
    // Keep touches, upholstery and puppets in the same graph coordinate system.
    // Geometry is built once on stage entry. No per-frame texture generation.
    private func configure(_ bus: State) {
        guard plan != bus.stage.id else { return }
        plan = bus.stage.id
        scenery.removeAllChildren()
        backdrop.removeAllChildren()
        world = VenueLayers(in: scenery, exterior: backdrop, stage: bus.stage)
        signs.prewarm(bus)
        pitch = CGFloat(bus.stage.layout?.pitch ?? 236)
        if let entry = bus.stage.layout?.doors.first {
            door = CGPoint(
                x: CGFloat(entry.x) + CGFloat(entry.width) / 2,
                y: Art.planSize.height - CGFloat(entry.y) - CGFloat(entry.height) / 2)
        } else {
            door = Art.door
        }
        reserve.position = door
        for node in pools + locks { node.removeFromParent() }
        pools.removeAll()
        locks.removeAll()
        let graph = bus.graph
        // No row interpolation. Collision, cloth, floor and face anchors all
        // start from the same authored center and the same inverted Y axis.
        centers = graph.seats.map { seat in
            CGPoint(x: CGFloat(seat.x), y: Art.planSize.height - CGFloat(seat.y))
        }
        cushions = centers.map { $0.adding(0, -112) }
        for seat in graph.ids {
            let point = head(seat).adding(0, -74)
            let scale = pitch / 306
            world?.seat(graph[seat], at: point, scale: scale)
            let pool = root.sprite(Art.light, Art.cream, 278 * scale, 183 * scale, 0)
            pool.position = point.adding(0, 64)
            pool.blendMode = .add
            pools.append(pool)
            let sprig = root.sprite(Art.feather, Art.gold, 86 * scale, 54 * scale, 2)
            sprig.position = point.adding(0, 8)
            locks.append(sprig)
        }
    }
    func layout(_ size: CGSize) {
        unit = camera.layout(size, root: root, backdrop: backdrop)
    }
    func reset() {
        landing.removeAll(); momentum.removeAll(); footfalls.removeAll()
        former.removeAll()
        camera.reset()
        peekRider = nil; hint = nil
        endTick = 0; warmth = 0; shown = false
        feel.reset()
        signs.reset()
        for node in flecks { node.removeAllActions(); node.alpha = 0 }
        for puppet in passengers { puppet.reset() }
    }
    func passenger(_ who: Species) -> Puppet { passengers[who.rawValue] }
    func dropped(_ who: Species, vector: CGVector) {
        let p = passenger(who)
        footfalls[who] = p.body.position
        momentum[who] = vector
    }
    func feet(_ seat: SeatID) -> CGPoint { cushions[seat.raw] }
    func targetSize(_ seat: SeatID) -> CGSize {
        let side = max(56 / unit, pitch)
        return CGSize(width: side, height: side)
    }
    func head(_ seat: SeatID) -> CGPoint { centers[seat.raw] }
    func hit(_ finger: CGPoint) -> SeatID? {
        var nearest: SeatID?
        var best = CGFloat.greatestFiniteMagnitude
        for raw in cushions.indices {
            let seat = SeatID(raw)
            let center = head(seat)
            let size = targetSize(seat)
            let width = size.width / 2, height = size.height / 2
            let dx = abs(finger.x - center.x), dy = abs(finger.y - center.y)
            if dx <= width && dy <= height {
                let distance = hypot(dx, dy)
                if distance < best { nearest = seat; best = distance }
            }
        }
        return nearest
    }
    func nearestRider(_ finger: CGPoint, in bus: State) -> Species? {
        // The full cushion accepts a tap, including transparent corners. A
        // vacant patch of aisle must not select the nearest seated passenger.
        if let seat = hit(finger) { return bus.seating.occupant(seat) }
        guard !bus.swaps.isEmpty else { return nil }
        var best = CGFloat.greatestFiniteMagnitude
        var rider: Species?
        for p in passengers where !p.body.isHidden && bus.swaps.contains(where: { $0.move.touches(p.who) }) {
            let delta = finger.distance(to: p.body.position.adding(0, p.height * 0.44))
            if delta < p.height * 0.5 && delta < best { best = delta; rider = p.who }
        }
        return rider
    }

    func commit(_ m: Move, tick: Int, reduced: Bool) {
        landing[m.mover] = tick
        if let who = m.displaced { landing[who] = tick }
        momentum[m.mover] = nil; footfalls[m.mover] = nil
        if !reduced { burst(at: feet(m.to).adding(0, 74), celebrate: false) }
    }
    func burst(at point: CGPoint, celebrate: Bool) {
        for n in 0..<(celebrate ? 14 : 7) {
            let angle = CGFloat(n) * 2.4
            let dist: CGFloat = celebrate ? 249 : 118
            let love = celebrate && n.isMultiple(of: 3)
            let color = love ? Art.coral : (n.isMultiple(of: 2) ? Art.cream : Art.gold)
            let fleck = flecks[nextFleck]
            nextFleck = (nextFleck + 1) % flecks.count
            fleck.removeAllActions()
            fleck.texture = love ? Art.heart : Art.star
            fleck.color = color
            fleck.size = CGSize(width: love ? 44 : 28, height: love ? 40 : 28)
            fleck.alpha = 1
            fleck.position = point
            fleck.setScale(0.2)
            let travel = SKAction.moveBy(
                x: cos(angle) * dist, y: sin(angle) * dist * 0.72 + 85, duration: 0.85)
            travel.timingMode = .easeOut
            fleck.run(
                .sequence([
                    .group([
                        travel, .sequence([.scale(to: 1, duration: 0.18), .fadeOut(withDuration: 0.67)]),
                    ])
                ]))
        }
    }
    func draw(_ bus: State, lift: Lift?, focus: Species?, time: CGFloat, idle: Int, reduced: Bool) {
        configure(bus)
        let daylight = WindowLight(bus)
        let aim = lift.flatMap { hand -> CGPoint? in
            guard let seat = bus.seating.seat(of: hand.rider) else { return nil }
            return head(seat).mixed(hand.target.map(head) ?? hand.position, 0.5)
        }
        camera.update(
            root: root, focus: aim, pending: !bus.swaps.isEmpty, reduced: reduced, seatSize: pitch * unit)
        world?.draw(bus, light: daylight, reduced: reduced, opacity: shellAlpha, time: time)
        let t = reduced ? 0 : time
        let pulse = 0.5 + 0.5 * sin(t * 4)
        let chosen = lift?.rider ?? focus
        let hover = lift?.target
        var preview: State?
        if let who = chosen, let hover { preview = bus.projected(who, to: hover) }
        if preview == nil && !bus.swaps.isEmpty {
            var arrival = bus
            for swap in bus.swaps {
                if let next = arrival.projected(swap.move.mover, to: swap.move.to) { arrival = next }
            }
            preview = arrival
        }
        for id in bus.graph.ids {
            let pool = pools[id.raw]
            let locked = bus.seating.locked(id)
            locks[id.raw].isHidden = !locked
            var light: CGFloat = 0
            if let who = chosen, bus.canMove(who, to: id) {
                light = hover == id ? 1 : 0.36
                pool.color = hover == id ? Art.gold : Art.cream
            }
            pool.alpha = locked ? 0 : light
        }
        for p in passengers {
            let who = p.who
            if !bus.stage.cast.contains(who) {
                p.body.isHidden = true
                p.base.isHidden = true
                continue
            }
            let location = bus.seating.location(who)
            let prior = former[who]
            former[who] = location
            let departing = location == .departed
            if departing {
                if prior != .departed && prior != nil { p.exit = time; p.exitPoint = p.body.position }
                if let exit = p.exit, time - exit < 1.45 && !reduced {
                    let f = min(1, (time - exit) / 1.45)
                    let destination = door
                    let origin = p.exitPoint ?? p.body.position
                    p.body.position = origin.mixed(destination, f).adding(0, abs(sin(f * .pi * 2)) * 125)
                    p.body.alpha = min(1, (1 - f) * 4)
                    p.body.zPosition = 45
                    p.base.isHidden = true
                } else {
                    p.body.isHidden = true; p.base.isHidden = true
                }
                continue
            }
            p.exit = nil
            p.body.isHidden = false
            p.base.isHidden = location == .waiting
            guard let seat = bus.seating.seat(of: who) else {
                p.body.position = door
                p.body.isHidden = true
                continue
            }
            let row = CGFloat(bus.graph[seat].y) / Art.planSize.height
            let reason = bus.concern(who)
            let phase =
                bus.happy
                ? t * 2.32 : t * (1.62 + CGFloat(who.rawValue) * 0.06) + CGFloat(who.rawValue) * 1.53
            var foot = feet(seat)
            var rotation = sin(phase) * 0.022
            var depth: CGFloat = 10 + row * 6
            var grow: CGFloat = 1
            var height: CGFloat = 236
            var facing: CGFloat = 1
            let swap = bus.swaps.first(where: { $0.move.touches(who) })
            let hand = lift?.rider == who
            let affected = preview?.seating.seat(of: who) != nil
            let smile = affected ? preview?.concern(who) == nil : reason == nil
            if who == .cat {
                let view = bus.preferredView
                let left = view == .left || (view != .right && feet(seat).x < Art.planCenter.x)
                facing = left ? -1 : 1
                foot.x += facing * 9
                if reason != nil { rotation += -facing * 0.045 }
            }
            if who == .duckling || who == .parentDuck {
                let other: Species = who == .duckling ? .parentDuck : .duckling
                if let friend = bus.seating.seat(of: other) {
                    let dir: CGFloat = feet(friend).x > foot.x ? 1 : -1
                    facing = who == .duckling && !smile ? dir : -dir
                    rotation -= dir * (smile ? 0.068 : 0.038)
                    foot.x += dir * (smile ? 9 : 5)
                    if !smile { foot.y += max(0, sin(phase * 2)) * 8 }
                }
            }
            if reason == .freshAir, let scent = bus.seating.seat(of: .skunk),
                bus.graph.links(seat).contains(scent.raw)
            {
                rotation += foot.x > feet(scent).x ? -0.115 : 0.115
            }
            if reason == .sightline || reason == .clearSightline { foot.x += 16 * sin(phase) }
            if reason == .sheltered || reason == .faceTravel {
                rotation += foot.x > Art.planCenter.x ? 0.09 : -0.09
            }
            if let warning = bus.warning, warning.rider == who { foot.y += pulse * 8 }
            if !smile { height *= 0.963 }
            if let swap, !hand {
                let moving = swap.move.mover == who
                let dest = moving ? swap.move.to : swap.move.from
                let a = min(1, CGFloat(bus.tick - swap.released) / CGFloat(bus.tuning.animTicks))
                let start = moving ? footfalls[who] ?? foot : foot
                let ease = a * a * (3 - 2 * a)
                let arc = reduced ? 0 : sin(a * .pi)
                let sign: CGFloat = moving ? 1 : -1
                foot = start.mixed(feet(dest), ease)
                if moving, let v = momentum[who], Ride.inheritVelocity {
                    foot = foot.adding(v.dx * arc * (1 - a), v.dy * arc * (1 - a))
                }
                foot = foot.adding(0, arc * (moving ? 76 : -22))
                rotation = sign * 0.10 * arc
                depth = moving ? 37 : 35
                grow = 1 + arc * 0.09
            } else if let lift, hand {
                foot = lift.position
                depth = 47
                grow = reduced ? 1 : 1.11
                rotation = reduced ? 0 : 0.035 * sin(t * 5)
            } else {
                momentum[who] = nil
                footfalls[who] = nil
                if let landed = landing[who] {
                    let age = CGFloat(bus.tick - landed)
                    if age < 18 && !reduced { grow -= 0.047 * sin(age * 0.42) * exp(-age * 0.13) }
                }
                if chosen == who && !reduced { foot.y += 3 + pulse * 3 }
            }
            if let before = prior, before == .waiting { p.body.position = door; p.arrival = time }
            if let start = p.arrival {
                let f = min(1, (time - start) / 0.64)
                if f == 1 || reduced || hand || swap != nil {
                    p.arrival = nil
                } else {
                    let start = door
                    foot = start.mixed(foot, 1 - (1 - f) * (1 - f)).adding(0, 147 * sin(f * .pi))
                    depth = 39; grow *= 0.65 + 0.35 * f
                }
            }
            let clamped = CGPoint(
                x: max(85, min(Art.planSize.width - 85, foot.x)),
                y: max(0, min(Art.planSize.height - height * grow, foot.y)))
            p.body.position =
                (!shown || reduced || hand || swap != nil) ? clamped : p.body.position.mixed(clamped, 0.35)
            p.body.alpha = 1
            p.body.zPosition = depth
            p.body.zRotation = reduced ? 0 : rotation
            p.height = height
            p.body.xScale = facing * grow * height / 443
            p.body.yScale = grow * (1 + sin(phase) * 0.016) * height / 443
            p.pose(content: smile, instant: !shown || reduced)
            p.tint(daylight)
            p.base.position = feet(seat).adding(0, 9)
            p.base.alpha = hand || swap != nil ? 0.16 : 0.56
            p.base.xScale = height / 255
        }
        shown = true
        warmth += ((bus.happy ? 1 : 0) - warmth) * 0.04
        if bus.ended { endTick = min(1, endTick + 0.01) }
        glow.alpha = 0.02 + warmth * 0.09 + endTick * 0.28
        reserve.alpha = bus.warning?.isTransit == true ? 0.32 + 0.22 * pulse : 0
        for (n, fleck) in ribbon.enumerated() {
            guard let lift, let seat = lift.target, preview != nil else { fleck.isHidden = true; continue }
            let f = (CGFloat(n) + (t * 4).truncatingRemainder(dividingBy: 1)) / CGFloat(ribbon.count)
            fleck.isHidden = false
            fleck.position = head(bus.seating.seat(of: lift.rider) ?? seat).mixed(head(seat), f).adding(
                0, sin(f * .pi) * 73)
            fleck.alpha = 0.42 + 0.5 * f
            fleck.setScale(0.80 + f * 0.85)
        }
        air.paint(bus: bus, cast: passengers, clock: t, reduced: reduced, ending: endTick, light: daylight)
        feel.draw(
            bus, cabin: self, preview: preview, lift: lift, focus: focus, idle: idle, time: time,
            reduced: reduced)
        signs.draw(bus, cabin: self, lift: lift, focus: focus, time: time, reduced: reduced)
    }
}

final class Puppet {
    let who: Species
    let body = SKNode()
    let base = SKSpriteNode(texture: Art.light, color: Art.shadow, size: CGSize(width: 286, height: 67))
    var height: CGFloat = 0
    var exitPoint: CGPoint?
    var exit: CGFloat?
    var arrival: CGFloat?
    let smiles: SKSpriteNode
    let frowns: SKSpriteNode
    private var content: Bool?
    init(_ rider: Species) {
        who = rider
        let name = Art.names[rider.rawValue]
        smiles = SKSpriteNode(texture: Art.load(name + "0", "Assets/Cast"))
        frowns = SKSpriteNode(texture: Art.load(name + "1", "Assets/Cast"))
        for sprite in [smiles, frowns] {
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.04)
            sprite.size = CGSize(width: 443, height: 443)
            body.addChild(sprite)
        }
        smiles.zPosition = 1
        base.colorBlendFactor = 1
        base.zPosition = 1
    }
    func tint(_ light: WindowLight) {
        let intensity = max(0, 1 - abs(light.source - body.position.y) / Art.planSize.height)
        for sprite in [smiles, frowns] {
            sprite.color = light.tint
            sprite.colorBlendFactor = light.strength * (0.35 + 0.65 * intensity)
        }
    }
    func reset() { exit = nil; arrival = nil; content = nil }
    func pose(content now: Bool, instant: Bool) {
        guard content != now else { return }
        content = now
        for node in [smiles, frowns] {
            node.removeAllActions()
            let target: CGFloat = (node === smiles) == now ? 1 : 0
            if instant { node.alpha = target } else { node.run(.fadeAlpha(to: target, duration: 0.115)) }
        }
    }
}

extension Cabin {
    /// Simulator tour checks the actual current scene transform independently
    /// of the offline model. At overview every target must clear the insets.
    func verifyGeometry(bus: State) -> Bool {
        guard ready, let scene = root.scene, let view = scene.view, scene.camera != nil,
            bus.graph.count == cushions.count, shellAlpha <= 0.2
        else { return false }
        let safe = view.bounds.inset(by: view.safeAreaInsets)
        let overview = abs(zoom - 1) < 0.001
        if overview {
            let window = PlayWindow(safe: safe, tablet: view.traitCollection.userInterfaceIdiom == .pad)
            guard abs(unit - window.unit) < 0.001, playFrame == window.frame else { return false }
        }
        for seat in bus.graph.ids {
            let point = head(seat)
            let screen = scene.convertPoint(toView: root.convert(point, to: scene))
            let local = root.convert(scene.convertPoint(fromView: screen), from: scene)
            guard local.distance(to: point) < 0.1, hit(local) == seat, hit(feet(seat)) == seat else {
                return false
            }
            guard overview else { continue }
            let target = targetSize(seat)
            let width = target.width * unit, height = target.height * unit
            let area = CGRect(
                x: screen.x - width / 2, y: screen.y - height / 2, width: width, height: height)
            guard min(width, height) >= 55.99, safe.contains(area),
                playFrame.insetBy(dx: -0.1, dy: -0.1).contains(area)
            else { return false }
            if let who = bus.seating.occupant(seat), passenger(who).height * unit < 44 { return false }
        }
        return true
    }
}
