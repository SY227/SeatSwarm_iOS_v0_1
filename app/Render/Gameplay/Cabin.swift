import SpriteKit
import UIKit
import os.signpost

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
    let ring = NeighbourRing()
    private let viewHighlights = ViewHighlights()
    #if targetEnvironment(simulator)
        var viewSeats: Set<SeatID> { viewHighlights.viewSeats }
        var wrongViewSeat: SeatID? { viewHighlights.wrongSeat }
    #endif
    let firstGuide = FirstRideGuide()
    #if DEBUG || targetEnvironment(simulator)
        func auditRingHits(_ room: State) -> Bool { ring.audit(room, cabin: self) }
    #endif
    let storyArt = StoryVisitArt()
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
    private var plan: UInt64?
    private var cushions: [CGPoint] = []
    private var centers: [CGPoint] = []
    private var propBounds = [PlanRect]()
    private var flecks = [SKSpriteNode]()
    private var nextFleck = 0
    private var pools = [SKSpriteNode]()
    private var dust = [SKSpriteNode]()
    // SpriteKit actions can run on multiple nodes. Allocate the immutable
    // parts with the scene, before the first release.
    private let dustMotion = [CGFloat(-1), 1].map { side in
        SKAction.group([
            .moveBy(x: side * 46, y: 28, duration: 2.0 / 60),
            .fadeOut(withDuration: 2.0 / 60),
        ])
    }
    private let celebrationMotion = Cabin.burstMotion(count: 14, distance: 249)
    private let smallBurstMotion = Cabin.burstMotion(count: 7, distance: 118)
    private static func burstMotion(count: Int, distance: CGFloat) -> [SKAction] {
        (0..<count).map { n in
            let angle = CGFloat(n) * 2.4
            let travel = SKAction.moveBy(
                x: cos(angle) * distance, y: sin(angle) * distance * 0.72 + 85, duration: 0.85)
            travel.timingMode = .easeOut
            return .sequence([
                .group([
                    travel, .sequence([.scale(to: 1, duration: 0.18), .fadeOut(withDuration: 0.67)]),
                ])
            ])
        }
    }
    private struct Spark {
        let point: CGPoint
        let index: Int
        var start: CGFloat?
    }
    private var sparks = [Spark?]()
    private var sweeping = false
    private var depressed = [Species: CGFloat]()
    private var rising = [Species: CGFloat]()
    private var liftTime: CGFloat?
    private var resolveStart: CGFloat?
    private var now: CGFloat = 0
    private var lean: CGFloat = 0
    private var priorX: CGFloat?

    private var footfalls = [Species: CGPoint]()
    private var momentum = [Species: CGVector]()
    private var former = [Species: Location]()
    private var warmth: CGFloat = 0
    private let air = Air()
    private var glow: SKSpriteNode!
    private var doorLight: SKSpriteNode!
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
        doorLight = root.sprite(Art.light, Art.cream, 220, 510, 2)
        doorLight.position = Art.door
        doorLight.blendMode = .add
        air.install(in: sky)
        feel.install(in: root)
        signs.install(in: root)
        ring.install(in: root)
        for _ in 0..<4 {
            let puff = root.sprite(Art.light, Art.cream, 68, 42, 8)
            puff.alpha = 0
            dust.append(puff)
        }
        for _ in 0..<42 {
            let fleck = root.sprite(Art.star, Art.gold, 30, 30, 51)
            fleck.alpha = 0
            flecks.append(fleck)
            sparks.append(nil)
        }
        for _ in 0..<12 { ribbon.append(root.sprite(Art.star, Art.cream, 22, 22, 40)) }
        layout(scene.size)
        ready = true
    }
    // Keep touches, upholstery and puppets in the same graph coordinate system.
    // Geometry is built once on stage entry. No per-frame texture generation.
    func configure(_ bus: State) {
        guard ready, plan != bus.stage.fingerprint else { return }
        let span = ClarityTiming.begin("Cabin layout")
        defer { span.end() }
        plan = bus.stage.fingerprint
        scenery.removeAllChildren()
        backdrop.removeAllChildren()
        world = VenueLayers(in: scenery, exterior: backdrop, stage: bus.stage)
        if BuildOptions.surprises { storyArt.prepare(bus.stage, in: self) }
        ring.prepare(bus.graph.count)
        if bus.stage.isTutorial { firstGuide.prepare(in: root) }
        pitch = CGFloat(bus.stage.layout?.pitch ?? 236)
        if let entry = bus.stage.layout?.doors.first {
            door = CGPoint(
                x: CGFloat(entry.x) + CGFloat(entry.width) / 2,
                y: Art.planSize.height - CGFloat(entry.y) - CGFloat(entry.height) / 2)
        } else {
            door = Art.door
        }
        doorLight.position = door
        for node in pools { node.removeFromParent() }
        pools.removeAll()
        propBounds = bus.venueLayout.props.map { prop in
            switch prop {
            case .cab(let r), .table(let r), .cart(let r), .speaker(let r): return r
            }
        }
        let graph = bus.graph
        // No row interpolation. Collision, cloth, floor and face anchors all
        // start from the same authored center and the same inverted Y axis.
        centers = graph.seats.map { seat in
            CGPoint(x: CGFloat(seat.x), y: Art.planSize.height - CGFloat(seat.y))
        }
        cushions = centers.map { $0.adding(0, -112) }
        viewHighlights.prepare(bus, cabin: self)
        for slot in bus.venueLayout.slots {
            let seat = slot.id
            let point = head(seat).adding(0, -74)
            let scale = pitch / 306
            world?.seat(graph[seat], at: point, scale: scale)
            let pool = root.sprite(Art.light, Art.cream, 278 * scale, 183 * scale, 0)
            pool.position = point.adding(0, 64)
            pool.blendMode = .add
            pools.append(pool)
        }
    }
    func layout(_ size: CGSize) {
        unit = camera.layout(size, root: root, backdrop: backdrop)
    }
    func reset() {
        momentum.removeAll(); footfalls.removeAll()
        former.removeAll()
        depressed.removeAll()
        rising.removeAll()
        liftTime = nil
        priorX = nil
        resolveStart = nil
        signs.graceUntil = 0
        for node in dust { node.removeAllActions(); node.alpha = 0 }
        camera.reset()
        peekRider = nil; hint = nil
        endTick = 0; warmth = 0; shown = false
        feel.reset()
        signs.reset()
        ring.reset()
        viewHighlights.reset()
        firstGuide.hide()
        clearFlecks()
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
        let inProp = propBounds.contains {
            $0.contains(x: Int(finger.x), y: Int(Art.planSize.height - finger.y))
        }
        var nearest: SeatID?
        var best = CGFloat.greatestFiniteMagnitude
        for raw in cushions.indices {
            let seat = SeatID(raw)
            let center = head(seat)
            let size = targetSize(seat)
            let width = size.width / 2, height = size.height / 2
            let dx = abs(finger.x - center.x), dy = abs(finger.y - center.y)
            // In a narrow pane, the padded target can extend far into an
            // aisle or the cab. Keep the actual cushion interactive.
            if inProp && max(dx, dy) > pitch / 2 { continue }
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
        feel.commit(m, tick: tick, reduced: reduced)
        momentum[m.mover] = nil; footfalls[m.mover] = nil
        if !reduced && BuildOptions.juice {
            world?.dip(m.to)
            if m.displaced != nil { world?.dip(m.from) }
            let p = feet(m.to).adding(0, 40)
            for (index, puff) in dust.enumerated() {
                let side: CGFloat = index.isMultiple(of: 2) ? -1 : 1
                puff.position = p.adding(side * CGFloat(29 + index * 7), 0)
                puff.alpha = 0.74
                puff.run(dustMotion[index % 2], withKey: "dust")
            }
        }
    }

    func grumble(_ who: Species) { depressed[who] = now }
    func resolve() { resolveStart = now }
    func wave(_ riders: [Species], delay: CGFloat = 0) {
        for (i, who) in riders.enumerated() {
            rising[who] = now + delay + CGFloat(i) * 0.09
        }
    }
    func skipCelebration() {
        resolveStart = nil
        rising.removeAll()
        clearFlecks()
    }
    private func clearFlecks() {
        sweeping = false
        for i in flecks.indices {
            sparks[i] = nil
            flecks[i].removeAllActions()
            flecks[i].alpha = 0
        }
    }

    func sweep(_ riders: [Species], _ room: State) {
        let points = riders.lazy.compactMap { room.seating.seat(of: $0) }
        guard let a = points.first, let b = points.last else { return }
        let first = head(a), last = head(b)
        sweeping = true
        for i in 0..<SweepMotion.count {
            let f = CGFloat(i) / CGFloat(SweepMotion.count - 1)
            let point = first.mixed(last, f).adding(0, sin(f * .pi) * 104)
            sparks[nextFleck] = Spark(point: point, index: i)
            nextFleck = (nextFleck + 1) % flecks.count
        }
    }

    // Reuse the celebration pool. No action graph is copied at landing,
    // and a second simultaneous chain can use different slots.
    private func drawSweep(_ time: CGFloat) {
        guard sweeping else { return }
        sweeping = false
        for i in sparks.indices {
            guard let spark = sparks[i] else { continue }
            let fleck = flecks[i]
            if spark.start == nil {
                sparks[i]?.start = time
                fleck.removeAllActions()
                fleck.texture = Art.star
                fleck.size = CGSize(width: 36, height: 36)
                fleck.color = spark.index.isMultiple(of: 2) ? Art.coral : Art.gold
                fleck.setScale(1)
            }
            let elapsed = Int((time - (spark.start ?? time)) * 1_000_000)
            if let frame = SweepMotion.sample(spark.index, elapsedUS: elapsed) {
                sweeping = true
                fleck.position = spark.point.adding(0, CGFloat(frame.riseMilli) / 1000)
                fleck.alpha = CGFloat(frame.opacityMilli) / 1000
            } else {
                sparks[i] = nil
                fleck.alpha = 0
            }
        }
    }

    func burst(at point: CGPoint, celebrate: Bool) {
        let motion = celebrate ? celebrationMotion : smallBurstMotion
        for n in motion.indices {
            let love = celebrate && n.isMultiple(of: 3)
            let color = love ? Art.coral : (n.isMultiple(of: 2) ? Art.cream : Art.gold)
            sparks[nextFleck] = nil
            let fleck = flecks[nextFleck]
            nextFleck = (nextFleck + 1) % flecks.count
            fleck.removeAllActions()
            fleck.texture = love ? Art.heart : Art.star
            fleck.color = color
            fleck.size = CGSize(width: love ? 44 : 28, height: love ? 40 : 28)
            fleck.alpha = 1
            fleck.position = point
            fleck.setScale(0.2)
            fleck.run(motion[n])
        }
    }
    func draw(_ bus: State, lift: Lift?, focus: Species?, time: CGFloat, idle: Int, reduced: Bool) {
        assert(plan == bus.stage.fingerprint)
        now = time
        drawSweep(time)
        if let hand = lift {
            if liftTime == nil { liftTime = time }
            let delta = hand.position.x - (priorX ?? hand.position.x)
            if abs(delta) > 0.5 { lean = delta > 0 ? -.pi / 30 : .pi / 30 }
            priorX = hand.position.x
        } else {
            liftTime = nil
            priorX = nil
            lean = 0
        }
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
        ring.follow(bus, in: self, focus: chosen, hover: hover, time: time, reduced: reduced)
        viewHighlights.draw(bus, focus: chosen, hover: hover, time: time, reduced: reduced)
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
            var light: CGFloat = 0
            if let who = chosen, bus.seating.seat(of: who) != id {
                light = hover == id ? 1 : 0.36
                pool.color = hover == id ? Art.gold : Art.cream
            }
            pool.alpha = light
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
                Adjacency.indices(of: seat, in: bus.graph).contains(scent.raw)
            {
                rotation += foot.x > feet(scent).x ? -0.115 : 0.115
            }
            if reason == .sightline || reason == .clearSightline { foot.x += 16 * sin(phase) }
            if reason == .sheltered || reason == .faceTravel {
                rotation += foot.x > Art.planCenter.x ? 0.09 : -0.09
            }
            if let warning = bus.warning, warning.rider == who { foot.y += pulse * 8 }
            if !smile { height *= 0.963 }
            let pose = feel.motion(
                who, in: bus, liftTime: hand ? liftTime : nil, swap: swap, happy: reason == nil,
                time: time, reduced: reduced)
            if let swap, !hand {
                let moving = swap.move.mover == who
                let dest = moving ? swap.move.to : swap.move.from
                let start = moving ? footfalls[who] ?? foot : foot
                let progress = CGFloat(pose.progressMilli) / 1000
                foot = start.mixed(feet(dest), progress)
                if moving, let v = momentum[who], Ride.inheritVelocity {
                    let weight = CGFloat(pose.rise) / CGFloat(Ride.swapRise) * (1 - progress)
                    foot = foot.adding(v.dx * weight, v.dy * weight)
                }
                foot.y += CGFloat(pose.rise)
                let forward: CGFloat = feet(swap.move.to).x >= feet(swap.move.from).x ? 1 : -1
                rotation = forward * CGFloat(pose.leanMilli) / 1000
                depth = moving ? 37 : 35
            } else if let lift, hand {
                foot = lift.position
                depth = 47
                rotation = reduced ? 0 : lean
            } else {
                momentum[who] = nil
                footfalls[who] = nil
                if pose != .still {
                    foot.y += CGFloat(pose.rise)
                    var tip = CGFloat(pose.leanMilli) / 1000
                    if (who == .bunny || who == .cat), let bunny = bus.seating.seat(of: .bunny),
                        let cat = bus.seating.seat(of: .cat), feet(bunny).x > feet(cat).x
                    {
                        tip = -tip
                    }
                    rotation += tip
                }
                if !reduced, let start = depressed[who] {
                    let f = min(1, max(0, (time - start) / 0.44))
                    height *= 1 - 0.09 * sin(f * .pi)
                    rotation -= 0.07 * sin(f * .pi)
                }
                if !reduced, let start = rising[who] {
                    let f = min(1, max(0, (time - start) / 0.45))
                    foot.y += 49 * sin(f * .pi)
                }
                if !reduced, let start = resolveStart {
                    let f = min(1, max(0, (time - start) / 1.2))
                    foot.y += 22 * sin(f * .pi) * (1 - f)
                    grow *= 1 + 0.045 * sin(f * .pi)
                }
                if chosen == who && !reduced { foot.y += 3 + pulse * 3 }
            }
            if let before = prior, before == .waiting || before == .departed {
                p.body.position = door; p.arrival = time
            }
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
            // Keep the head and finger anchors independent of compression.
            let horizontal = grow * CGFloat(pose.xMilli) / 1000
            let vertical = grow * CGFloat(pose.yMilli) / 1000
            let clamped = CGPoint(
                x: max(85, min(Art.planSize.width - 85, foot.x)),
                y: max(0, min(Art.planSize.height - height * vertical, foot.y)))
            let direct = !shown || reduced || hand || swap != nil || pose != .still
            p.body.position = direct ? clamped : p.body.position.mixed(clamped, 0.35)
            p.body.alpha = firstGuide.dragging && who != .duckling && who != .parentDuck ? 0.68 : 1
            p.body.zPosition = depth
            p.body.zRotation = reduced ? 0 : rotation
            p.height = height
            p.body.xScale = facing * horizontal * height / 443
            p.body.yScale = vertical * (1 + sin(phase) * 0.016) * height / 443
            p.pose(content: smile, instant: !shown || reduced)
            p.tint(daylight)
            p.base.position = feet(seat).adding(0, 9)
            p.base.alpha = hand || swap != nil ? 0.16 : 0.56
            p.base.xScale = height / 255
        }
        shown = true
        warmth += ((bus.happy ? 1 : 0) - warmth) * 0.04
        if bus.ended { endTick = min(1, endTick + 0.01) }
        let resolve = resolveStart.map { sin(min(1, max(0, (time - $0) / 1.2)) * CGFloat.pi) } ?? 0
        glow.alpha = 0.02 + warmth * 0.09 + endTick * 0.28 + 0.16 * resolve
        doorLight.alpha = bus.warning?.isTransit == true ? 0.32 + 0.22 * pulse : 0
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
        if BuildOptions.surprises { storyVisit(bus, reduced: reduced, selected: chosen) }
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
        smiles = SKSpriteNode(texture: Prewarm.castTexture(rider, smiling: true))
        frowns = SKSpriteNode(texture: Prewarm.castTexture(rider, smiling: false))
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
        // RiderFeel.posture supplies the frown's shade and blend in this same draw.
        smiles.color = light.tint
        smiles.colorBlendFactor = light.strength * (0.35 + 0.65 * intensity)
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
            bus.graph.count == cushions.count, world?.seatCount == bus.venueLayout.slots.count,
            shellAlpha <= 0.2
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
