import SpriteKit
import UIKit

extension State {
    /// All cues use the same authoritative side and advance notice as the simulation.
    var preferredView: Side {
        switch warning {
        case .sunLeft: return .left
        case .sunRight: return .right
        case .openSky, .dogOff, .skunkOff: if upcoming == nil { return .both }
        case .dogOn, .skunkOn: if upcoming == nil { return sun.map { $0 == 0 ? .left : .right } ?? .both }
        default: break
        }
        let segment = upcoming ?? exterior
        if exteriorSystemic
            && rules(.cat).contains(where: {
                if case .scenery = $0.preference { return true }
                return $0.preference == .openView
            })
        {
            let closed = segment.scenery == .wall || segment.scenery == .tunnel
            switch segment.side {
            case .left: return closed ? .right : .left
            case .right: return closed ? .left : .right
            default: break
            }
        }
        return litWindow.map { $0 == 0 ? .left : .right } ?? .both
    }
}

struct WindowLight {
    let tint: UIColor
    let strength: CGFloat
    let source: CGFloat
    let glow: CGFloat

    init(_ bus: State) {
        let segment = bus.exterior
        let scale = CGFloat(segment.light) / 100
        switch bus.stage.venue {
        case .bus: tint = scale > 0.49 ? Art.cream : Art.lilac
        case .cafe: tint = Art.ivory
        case .theater: tint = scale > 0.58 ? Art.spray : Art.lilac
        case .wedding: tint = Art.gold
        case .ferry: tint = segment.side == .left ? Art.rose : Art.spray
        case .concert: tint = scale > 0.5 ? Art.rose : Art.lilac
        }
        strength = 0.035 + (1 - scale) * 0.115
        glow = 0.03 + scale * 0.12
        switch segment.side {
        case .left: source = 226
        case .right: source = Art.size.width - 226
        default: source = Art.center.x
        }
    }
}

/// Presentation uses integer simulation ticks and the recorded scenic offset.
/// No active or upcoming segment is inferred from the animation clock.
struct Passage {
    let time: CGFloat
    let lead: CGFloat
    init(tick: Int, offset: Int, warningAt: Int?, reduced: Bool) {
        let seconds = reduced ? 0 : CGFloat(tick) / CGFloat(Ride.hz)
        time = seconds + CGFloat(offset) / 1024 * 8
        let fraction = CGFloat((warningAt ?? tick) - tick) / CGFloat(Ride.telegraphTicks)
        lead = reduced ? 0.7 : max(0, min(1, 1 - fraction))
    }
    var horizon: CGFloat { 92 * sin(time * 0.042) }
    func passing(_ n: Int, near: Bool) -> CGFloat {
        let speed: CGFloat = near ? 154 : 52
        let span: CGFloat = near ? 600 : 740
        let stride: CGFloat = near ? 1 : 0.5
        let f = time * speed / span + CGFloat(n / 2) * stride + CGFloat(n % 2) * 0.39
        return f.truncatingRemainder(dividingBy: 1)
    }
    var previewSize: CGFloat { 0.58 + lead * 0.42 }
}

/// Single crop pass for glass, side panes, and the door. The backdrop remains
/// opaque behind the apertures so rotation and first appearance never flash black.
final class WindowWorld {
    private let clip = SKCropNode()
    private let horizon = SKSpriteNode(texture: Art.load("bus", "Assets/Venues", "jpg"))
    private var trees: [SKSpriteNode] = []
    private var lamps: [SKSpriteNode] = []
    private var birds: [SKSpriteNode] = []
    private let focus = SKSpriteNode(texture: ScenicArt.beacon)
    private let future = SKSpriteNode(texture: ScenicArt.beacon)
    private let gleam = SKSpriteNode(texture: Art.light)
    private let pool = SKSpriteNode(texture: Art.light)
    private let sweep = SKSpriteNode(texture: Art.light)
    private let obstruction = SKSpriteNode(color: Art.shadow, size: CGSize(width: 350, height: 555))

    func install(in root: SKNode) {
        let glass = SKSpriteNode(texture: ScenicArt.shuttleGlass, color: .white, size: Art.size)
        glass.position = Art.center
        clip.maskNode = glass
        clip.zPosition = -4
        root.addChild(clip)
        horizon.size = CGSize(width: 2080, height: 580)
        clip.addChild(horizon)
        for _ in 0..<4 {
            let tree = SKSpriteNode(texture: ScenicArt.orchard)
            tree.size = CGSize(width: 158, height: 119)
            tree.zPosition = 1
            clip.addChild(tree)
            trees.append(tree)
        }
        for _ in 0..<2 {
            let lamp = SKSpriteNode(texture: ScenicArt.roadside)
            lamp.size = CGSize(width: 248, height: 242)
            lamp.zPosition = 2
            clip.addChild(lamp)
            lamps.append(lamp)
        }
        for _ in 0..<3 {
            birds.append(clip.sprite(ScenicArt.bird, Art.teal, 31, 11, 3))
        }
        for (i, node) in [pool, focus, gleam, future, sweep].enumerated() {
            clip.addChild(node)
            node.zPosition = CGFloat(i + 4)
        }
        for node in [focus, future] { node.size = CGSize(width: 158, height: 119) }
        for n in [pool, gleam, sweep] {
            n.colorBlendFactor = 1
            n.blendMode = .add
            n.size = CGSize(width: 285, height: 198)
        }
        sweep.size = CGSize(width: 475, height: 660)
        obstruction.zPosition = 9
        clip.addChild(obstruction)
    }

    func draw(_ bus: State, light: WindowLight, reduced: Bool) {
        let route = Passage(
            tick: bus.tick, offset: bus.scenicOffset, warningAt: bus.upcoming?.at, reduced: reduced)
        let segment = bus.exterior
        obstruction.isHidden = segment.scenery != .wall && segment.scenery != .tunnel
        obstruction.alpha = 0.72
        obstruction.position = CGPoint(x: segment.side == .left ? 165 : Art.size.width - 165, y: 568)
        horizon.position = CGPoint(x: Art.center.x + route.horizon, y: 618)
        horizon.color = light.tint
        horizon.colorBlendFactor = light.strength
        sweep.position = CGPoint(x: light.source, y: 561)
        sweep.alpha = light.glow + 0.03
        sweep.color = light.tint
        for (i, tree) in trees.enumerated() {
            let f = route.passing(i, near: false)
            let sign: CGFloat = i.isMultiple(of: 2) ? -1 : 1
            tree.position = CGPoint(x: Art.center.x + sign * (292 + f * 740), y: 626 - 105 * f * f)
            tree.setScale(0.45 + f * 1.66)
            tree.alpha = min(0.91, f * 8)
        }
        for (i, lamp) in lamps.enumerated() {
            let f = route.passing(i, near: true)
            let x = 520 + 600 * f
            lamp.position = CGPoint(x: Art.center.x + (i == 0 ? -x : x), y: 603 - 92 * f)
            lamp.setScale(0.57 + f * 0.94)
            lamp.alpha = min(0.97, f * 14)
        }
        for (i, bird) in birds.enumerated() {
            let flight = (route.time * 0.052).truncatingRemainder(dividingBy: 1)
            let x = 215 + 1390 * flight - CGFloat(i) * 36
            bird.position = CGPoint(x: x, y: 702 + sin(route.time + CGFloat(i)) * 14 - CGFloat(i) * 7)
            bird.yScale = 0.55 + 0.48 * sin(route.time * 6 + CGFloat(i))
            bird.alpha = 0.67 * sin(.pi * flight)
        }
        show(bus.exterior, on: focus, glow: pool, scale: 1, phase: route.time)
        focus.alpha = bus.upcoming == nil ? 1 : 0.36
        pool.alpha = focus.alpha * 0.29
        future.isHidden = bus.upcoming == nil
        gleam.isHidden = future.isHidden
        if let next = bus.upcoming {
            show(next, on: future, glow: gleam, scale: route.previewSize, phase: route.time)
            gleam.alpha = 0.58
        }
    }

    private func show(
        _ segment: Segment, on node: SKSpriteNode, glow: SKSpriteNode, scale: CGFloat, phase: CGFloat
    ) {
        let sign: CGFloat
        switch segment.side {
        case .left: sign = -1
        case .right: sign = 1
        default: sign = 0
        }
        let x = Art.center.x + sign * (376 + 16 * sin(phase * 0.29))
        let y: CGFloat = sign == 0 ? 655 : 675
        node.position = CGPoint(x: x, y: y - (1 - scale) * 26)
        node.texture = ScenicArt.feature(segment.scenery)
        node.setScale(scale)
        glow.position = node.position
        glow.color = segment.scenery == .water ? .white : Art.gold
    }
}
