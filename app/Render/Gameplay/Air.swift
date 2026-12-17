import SpriteKit
import UIKit

/// Pooled particles remain tied to a passenger even during a retarget.
final class Air {
    private var motes: [SKSpriteNode] = []
    private var perfume: [SKSpriteNode] = []
    private var notes: [SKSpriteNode] = []
    private var hearts: [SKSpriteNode] = []
    private var invitation: [SKSpriteNode] = []
    private var sideLight: [SKSpriteNode] = []
    private var vibration: [SKSpriteNode] = []
    private var sunshine: SKSpriteNode!
    private var shade: SKSpriteNode!

    func install(in world: SKNode) {
        for i in 0..<30 {
            let mote = world.sprite(i.isMultiple(of: 4) ? Art.star : Art.light, Art.cream, 18, 18, 27)
            mote.blendMode = .add
            motes.append(mote)
        }
        for _ in 0..<25 {
            let puff = world.sprite(Art.light, Art.lilac, 40, 43, 23)
            puff.blendMode = .add
            perfume.append(puff)
        }
        for _ in 0..<4 { notes.append(world.sprite(Art.note, Art.teal, 46, 54, 24)) }
        for _ in 0..<5 { hearts.append(world.sprite(Art.heart, Art.coral, 37, 34, 24)) }
        for _ in 0..<3 { invitation.append(world.sprite(Art.heart, Art.rose, 33, 31, 24)) }
        for _ in 0..<2 {
            let beam = world.sprite(Art.light, Art.cream, 1800, 487, 0)
            beam.blendMode = .add
            sideLight.append(beam)
        }
        for _ in 0..<8 { vibration.append(world.sprite(Art.note, Art.shadow, 47, 50, 19)) }
        sunshine = world.sprite(Art.light, Art.gold, 2350, 1200, -1)
        sunshine.blendMode = .add
        shade = world.sprite(Art.light, Art.shadow, 1320, 1760, 22)
    }
    func paint(
        bus: State, cast: [Puppet], clock t: CGFloat, reduced: Bool, ending: CGFloat, light: WindowLight
    ) {
        let pulse = sin(t * 2.6)
        sunshine.color = light.tint
        sunshine.position = CGPoint(x: Art.planCenter.x, y: light.source)
        sunshine.alpha = light.glow + ending * 0.10
        let travel = CGFloat(bus.tick) / CGFloat(Ride.hz)
        shade.position = CGPoint(
            x: reduced ? -400 : -650 + 3200 * (travel * 0.086).truncatingRemainder(dividingBy: 1), y: 450)
        shade.zRotation = 0.54
        shade.alpha = (!reduced && (bus.stage.venue == .bus || bus.stage.venue == .ferry)) ? 0.085 : 0
        for (n, m) in motes.enumerated() {
            let id = CGFloat(n)
            let cycle = (t * 0.115 + id * 0.37).truncatingRemainder(dividingBy: 1)
            let x = 34 + CGFloat(n * 677 % 1770) + 28 * sin(t * 0.6 + id)
            m.position = CGPoint(x: x, y: 24 + CGFloat(n * 213 % 1000) + 140 * cycle)
            m.setScale(0.43 + 0.37 * sin(id * 4 + t) + ending * 0.67)
            m.alpha = sin(cycle * .pi) * (0.49 + ending * 0.51)
        }
        let cat = cast[Species.cat.rawValue]
        let blocked = bus.concern(.cat) == .sightline
        let scent = cast[Species.skunk.rawValue]
        let parrot = cast[Species.parrot.rawValue]
        let duck = cast[Species.duckling.rawValue]
        let parent = cast[Species.parentDuck.rawValue]
        let owl = cast[Species.owl.rawValue]
        let troubled = bus.seating.seat(of: .owl) != nil && bus.concern(.owl) != nil
        let affected = bus.stage.cast.first { who in
            guard let seat = bus.seating.seat(of: who), bus.concern(who) == .freshAir else { return false }
            return Adjacency.indices(of: seat, in: bus.graph).contains {
                bus.seating.occupant(SeatID($0)) == .skunk
            }
        }
        let fumes = affected != nil
        let nose = affected.map { cast[$0.rawValue] } ?? cat
        for (i, swirl) in perfume.enumerated() {
            let f = CGFloat(i) / CGFloat(perfume.count)
            let a = sin(8.7 * f - t * 2.1)
            let closest = scent.body.position
            let side: CGFloat = nose.body.position.x > closest.x ? 1 : -1
            let spread: CGFloat = fumes ? 194 : 38
            let x = (90 + spread * f + a * (13 + 28 * f)) * side
            let y = 102 + (fumes ? 104 : 225) * f
            swirl.position = closest.adding(x, y)
            swirl.alpha = scent.body.isHidden ? 0 : (0.23 + 0.085 * a) * sin(f * .pi)
            swirl.setScale(0.68 + f * 1.3)
        }
        for (n, note) in notes.enumerated() {
            let f = (CGFloat(n) * 0.25 + t * 0.49).truncatingRemainder(dividingBy: 1)
            let dir: CGFloat = parrot.body.position.x > owl.body.position.x ? -1 : 1
            let whereTo = parrot.body.position.adding(dir * (93 + 114 * f), parrot.height * 0.62 + 162 * f)
            note.position = whereTo
            note.zRotation = -dir * 0.35 + sin(t * 4 + CGFloat(n)) * 0.20
            note.color = n.isMultiple(of: 2) ? Art.teal : Art.shadow
            note.alpha = parrot.body.isHidden ? 0 : sin(f * .pi) * (troubled ? 1 : 0.79)
            note.setScale(0.68 + f * 0.52)
        }
        let united = bus.satisfied(.near(.parentDuck), for: .duckling)
        for (i, heart) in hearts.enumerated() {
            heart.isHidden = duck.body.isHidden || parent.body.isHidden
            if heart.isHidden { continue }
            let f = (CGFloat(i) * 0.28 + t * 0.42).truncatingRemainder(dividingBy: 1)
            let start = duck.body.position.adding(0, duck.height * 0.85)
            let end = parent.body.position.adding(0, parent.height * 0.9)
            if united {
                heart.position = start.mixed(end, 0.5).adding(sin(9 * f) * 23, 85 * f)
                heart.alpha = i > 1 ? 0 : sin(f * .pi) * 0.95
                heart.setScale(0.72 + f * 0.40)
            } else {
                // Two matching hearts signal that the separated pair belongs together.
                heart.position = (i.isMultiple(of: 2) ? start : end).adding(0, 11 + f * 63)
                heart.alpha = i > 3 ? 0 : 0.92 * sin(f * .pi)
                heart.setScale(0.61 + f * 0.48)
            }
        }
        let dog = cast[Species.dog.rawValue]
        let looking = !dog.body.isHidden && bus.concern(.dog) == .nearGroup
        for (i, heart) in invitation.enumerated() {
            heart.isHidden = !looking
            if !looking { continue }
            let f = (CGFloat(i) / 3 + t * 0.36).truncatingRemainder(dividingBy: 1)
            let side: CGFloat = duck.body.position.x < dog.body.position.x ? -1 : 1
            heart.position = dog.body.position.adding(side * (64 + f * 93), dog.height * 0.70 + 55 * f)
            heart.zRotation = -side * 0.2
            heart.alpha = 0.87 * sin(f * .pi)
        }
        let wantsLight = bus.seating.seat(of: .cat) != nil && bus.concern(.cat)?.family == .view
        let preferred = bus.preferredView
        for (i, beam) in sideLight.enumerated() {
            beam.position = CGPoint(x: Art.planCenter.x, y: i == 0 ? 1050 : 150)
            let inAudience = bus.stage.venue == .theater || bus.stage.venue == .concert
            beam.zRotation = (i == 0 ? 1 : -1) * (inAudience ? 0.08 : 0.45)
            let bright = preferred == .both || (i == 0 ? preferred == .left : preferred == .right)
            let attention =
                wantsLight || blocked || bus.warning?.rider == .cat || bus.warning?.isTransit == true
                || bus.warning == .openSky || (bus.upcoming != nil && bus.exteriorSystemic)
            beam.color = light.tint
            let strength: CGFloat = inAudience ? 0.38 : 0.65
            beam.alpha = bright ? strength * (attention ? 0.42 + 0.08 * pulse : 0.16) : 0.02
        }
        let noise =
            bus.warning == .openSky
            ? nil : bus.warning == .frontNoise ? 0 : (bus.warning == .rearNoise ? 1 : bus.noisyRow)
        let row = bus.graph.seats.filter { $0.row == noise }
        for (i, sound) in vibration.enumerated() {
            let f = (CGFloat(i % 4) * 0.25 + t * 0.53).truncatingRemainder(dividingBy: 1)
            let side: CGFloat = i < 4 ? 1 : -1
            guard let seat = i < 4 ? row.first : row.last else {
                sound.alpha = 0
                continue
            }
            let x = CGFloat(seat.x) - side * (110 + 35 * f)
            let y = Art.planSize.height - CGFloat(seat.y)
            sound.position = CGPoint(x: x, y: y + 74 * f)
            sound.zRotation = -side * 0.28
            sound.alpha = noise == nil ? 0 : sin(f * .pi) * (troubled ? 0.94 : 0.52)
        }
    }
}
