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
    private(set) var ready = false
    let passengers = Species.allCases.map { Puppet($0) }
    private let scenery = SKNode()
    private var outside: WindowWorld?
    private var layers: VenueLayers?
    private var room: Venue?
    private var plan: Int?
    private var cushions: [CGPoint] = []
    private var targets: [CGSize] = []
    private var centers: [CGPoint] = []
    private var scales: [CGFloat] = []
    private let backdrop = SKSpriteNode(color: Art.shadow, size: Art.size)
    private let image = SKSpriteNode(color: .white, size: Art.size)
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
    private var oldHint: (Species, SeatID)?
    private var hintTick = -1
    private var hintReady = false
    private var hintFor: Species?
    private var endTick: CGFloat = 0
    private var shown = false
    private var unit: CGFloat = 1

    func install(in scene: SKScene) {
        image.position = Art.center
        image.zPosition = -5
        root.addChild(image)
        backdrop.zPosition = -20
        backdrop.color = Art.shadow
        backdrop.colorBlendFactor = 0.67
        scene.addChild(backdrop)
        scene.addChild(root)
        root.addChild(sky)
        root.addChild(scenery)
        for p in passengers { root.addChild(p.body); root.addChild(p.base) }
        glow = root.sprite(Art.light, Art.gold, 2160, 1210, 60)
        glow.position = Art.center
        glow.blendMode = .add
        reserve = root.sprite(Art.light, Art.cream, 220, 510, 2)
        reserve.position = Art.door
        reserve.blendMode = .add
        air.install(in: sky)
        for _ in 0..<12 { ribbon.append(root.sprite(Art.star, Art.cream, 22, 22, 40)) }
        layout(scene.size)
        ready = true
    }
    // Keep touches, upholstery and puppets in the same graph coordinate system.
    // Geometry is built once on stage entry. No per-frame texture generation.
    private func configure(_ bus: State) {
        guard plan != bus.stage.id else { return }
        plan = bus.stage.id
        reset()
        let venue = bus.stage.venue
        if room != venue {
            room = venue
            let art = venue == .bus ? Art.load("Shuttle") : Art.load(venue.rawValue, "Assets/Venues", "jpg")
            backdrop.texture = art
            image.texture = art
        }
        scenery.removeAllChildren()
        outside = nil
        layers = nil
        if venue == .bus {
            let window = WindowWorld()
            window.install(in: scenery)
            outside = window
        } else {
            layers = VenueLayers(in: scenery, stage: bus.stage, painting: image.texture)
        }
        for node in pools + locks { node.removeFromParent() }
        pools.removeAll()
        locks.removeAll()
        scales.removeAll()
        targets.removeAll()
        centers.removeAll()
        let graph = bus.graph
        cushions = graph.seats.map { CGPoint(x: CGFloat($0.x), y: Art.size.height - CGFloat($0.y)) }
        for seat in graph.ids {
            let front = graph[seat].row == 0
            let point = feet(seat)
            let spacing = graph.ids.filter { $0 != seat }.map { point.distance(to: feet($0)) }.min() ?? 320
            let scale = max(0.68, min(1, spacing / 252))
            scales.append(scale)
            centers.append(point.adding(0, (front ? 103 : 115) * scale))
            targets.append(CGSize(width: (front ? 262 : 330) * scale, height: 320 * scale))
            let pool = root.sprite(Art.light, Art.cream, (front ? 295 : 368) * scale, 153 * scale, 0)
            pool.position = point.adding(0, 4)
            pool.blendMode = .add
            pools.append(pool)
            let sprig = root.sprite(Art.feather, Art.gold, 86 * scale, 54 * scale, 2)
            sprig.position = point.adding(0, 8)
            locks.append(sprig)
        }
    }
    func layout(_ size: CGSize) {
        let fit = min(size.width / Art.size.width, size.height / Art.size.height)
        let cover = max(size.width / Art.size.width, size.height / Art.size.height)
        unit = max(0.05, min(cover, fit * 1.055))
        root.setScale(unit)
        let middle = CGPoint(x: size.width / 2, y: size.height / 2)
        root.position = middle.adding(-Art.center.x * unit, -Art.center.y * unit)
        backdrop.position = middle
        backdrop.size = CGSize(width: Art.size.width * cover, height: Art.size.height * cover)
    }
    func reset() {
        landing.removeAll(); momentum.removeAll(); footfalls.removeAll()
        former.removeAll()
        oldHint = nil; hintFor = nil; hintTick = -1; hintReady = false; endTick = 0; warmth = 0; shown = false
        for puppet in passengers { puppet.reset() }
    }
    func passenger(_ who: Species) -> Puppet { passengers[who.rawValue] }
    func dropped(_ who: Species, vector: CGVector) {
        let p = passenger(who)
        footfalls[who] = p.body.position
        momentum[who] = vector
    }
    func feet(_ seat: SeatID) -> CGPoint { cushions[seat.raw] }
    func targetSize(_ seat: SeatID) -> CGSize { targets[seat.raw] }
    func head(_ seat: SeatID) -> CGPoint { centers[seat.raw] }
    func hit(_ finger: CGPoint) -> SeatID? {
        var nearest: SeatID?
        var best = CGFloat.greatestFiniteMagnitude
        for raw in cushions.indices {
            let seat = SeatID(raw)
            let center = head(seat)
            let minimum = CGFloat(Ride.minTargetPoints) / (2 * unit)
            let width = max(minimum, targets[raw].width / 2)
            let height = max(minimum, targets[raw].height / 2)
            let dx = abs(finger.x - center.x), dy = abs(finger.y - center.y)
            if dx <= width && dy <= height {
                let distance = hypot(dx, dy)
                if distance < best { nearest = seat; best = distance }
            }
        }
        return nearest
    }
    func nearestRider(_ finger: CGPoint, in bus: State) -> Species? {
        var best = CGFloat.greatestFiniteMagnitude
        var rider: Species?
        for p in passengers where !p.body.isHidden && bus.seating.seat(of: p.who) != nil {
            let delta = finger.distance(to: p.body.position.adding(0, p.height * 0.44))
            if delta < p.height * 0.54 && delta < best { best = delta; rider = p.who }
        }
        return rider ?? hit(finger).flatMap { bus.seating.occupant($0) }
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
            let fleck = root.sprite(love ? Art.heart : Art.star, color, love ? 44 : 28, love ? 40 : 28, 51)
            fleck.position = point
            fleck.setScale(0.2)
            let travel = SKAction.moveBy(
                x: cos(angle) * dist, y: sin(angle) * dist * 0.72 + 85, duration: 0.85)
            travel.timingMode = .easeOut
            fleck.run(
                .sequence([
                    .group([
                        travel, .sequence([.scale(to: 1, duration: 0.18), .fadeOut(withDuration: 0.67)]),
                    ]), .removeFromParent(),
                ]))
        }
    }
    func draw(_ bus: State, lift: Lift?, focus: Species?, time: CGFloat, idle: Int, reduced: Bool) {
        configure(bus)
        let daylight = WindowLight(bus)
        outside?.draw(bus, light: daylight, reduced: reduced)
        layers?.draw(bus, light: daylight, reduced: reduced)
        let t = reduced ? 0 : time
        let pulse = 0.5 + 0.5 * sin(t * 4)
        let chosen = lift?.rider ?? focus
        if bus.tick != hintTick || chosen != hintFor {
            // No autopilot. Only the best first exchange is revealed by a little
            // glint on the upholstery after a pause, or when a rider is tapped.
            if chosen != hintFor || (idle < 345 && chosen == nil) || bus.disruption || !bus.swaps.isEmpty
                || !bus.lastCommits.isEmpty
            {
                hintReady = false
                oldHint = nil
            }
            if !bus.happy && bus.swaps.isEmpty && !hintReady && (chosen != nil || idle >= 345) {
                oldHint = suggestion(bus, for: chosen)
                hintReady = true
            }
            hintFor = chosen; hintTick = bus.tick
        }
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
            let person = bus.seating.occupant(id)
            let locked = bus.seating.locked(id)
            locks[id.raw].isHidden = !locked
            var light: CGFloat = person == nil ? 0.06 : 0
            if let c = person, bus.concern(c) == nil { light = 0.13 }
            pool.color = Art.cream
            if let who = chosen, bus.canMove(who, to: id) {
                let best = oldHint?.1 == id
                light = best ? 0.63 + pulse * 0.23 : 0.31
                pool.color = best ? Art.gold : Art.cream
                if hover == id { light = 1; pool.color = .white }
            } else if chosen == nil, let pair = oldHint, pair.1 == id || pair.0 == person {
                light = 0.30 + 0.35 * pulse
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
                if prior != .departed && prior != nil { p.exit = time }
                if let exit = p.exit, time - exit < 0.69 && !reduced {
                    let f = min(1, (time - exit) / 0.69)
                    p.body.position = p.body.position.mixed(Art.door, 0.14)
                    p.body.alpha = 1 - f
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
                p.body.position = Art.door.adding(-17, -73)
                p.body.alpha = 0.95
                p.body.setScale(0.67)
                p.body.zPosition = 32
                p.pose(content: true, instant: true)
                continue
            }
            let row = CGFloat(min(1, bus.graph[seat].row))
            let reason = bus.concern(who)
            let phase =
                bus.happy
                ? t * 2.32 : t * (1.62 + CGFloat(who.rawValue) * 0.06) + CGFloat(who.rawValue) * 1.53
            var foot = feet(seat)
            var rotation = sin(phase) * 0.022
            var depth: CGFloat = 10 + row * 6
            var grow: CGFloat = 1
            var height = p.fullHeight * (0.93 + row * 0.08) * scales[seat.raw]
            var facing: CGFloat = 1
            let swap = bus.swaps.first(where: { $0.move.touches(who) })
            let hand = lift?.rider == who
            let affected = preview?.seating.seat(of: who) != nil
            let smile = affected ? preview?.concern(who) == nil : reason == nil
            if who == .cat {
                let view = bus.preferredView
                let left = view == .left || (view != .right && feet(seat).x < Art.center.x)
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
                    foot.x += dir * (smile ? (row == 1 ? 55 : 37) : 12)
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
                rotation += foot.x > Art.center.x ? 0.09 : -0.09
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
                if chosen == who { foot.y += 12 + pulse * 7; grow = 1.055 }
            }
            if let before = prior, before == .waiting { p.body.position = Art.door; p.arrival = time }
            if let start = p.arrival {
                let f = min(1, (time - start) / 0.64)
                if f == 1 || reduced || hand || swap != nil {
                    p.arrival = nil
                } else {
                    foot = Art.door.mixed(foot, 1 - (1 - f) * (1 - f)); depth = 39; grow *= 0.65 + 0.35 * f
                }
            }
            let clamped = CGPoint(x: max(85, min(1764, foot.x)), y: max(12, min(823 - height * grow, foot.y)))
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
            fleck.setScale(0.45 + f * 0.7)
        }
        air.paint(bus: bus, cast: passengers, clock: t, reduced: reduced, ending: endTick, light: daylight)
    }

    private func suggestion(_ bus: State, for selected: Species?) -> (Species, SeatID)? {
        var high = bus.score
        var choice: (Species, SeatID)?
        for who in selected.map({ [$0] }) ?? Species.allCases {
            for raw in cushions.indices {
                let seat = SeatID(raw)
                if let test = bus.projected(who, to: seat), test.score > high {
                    high = test.score
                    choice = (who, seat)
                }
            }
        }
        return choice
    }
}

final class Puppet {
    let who: Species
    let body = SKNode()
    let base = SKSpriteNode(texture: Art.light, color: Art.shadow, size: CGSize(width: 286, height: 67))
    let fullHeight: CGFloat
    var height: CGFloat = 0
    var exit: CGFloat?
    var arrival: CGFloat?
    private let smiles: SKSpriteNode
    private let frowns: SKSpriteNode
    private var content: Bool?
    init(_ rider: Species) {
        who = rider
        fullHeight = [276, 266, 269, 259, 304, 210, 273, 312][rider.rawValue]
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
        let intensity = max(0, 1 - abs(light.source - body.position.x) / Art.size.width)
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
