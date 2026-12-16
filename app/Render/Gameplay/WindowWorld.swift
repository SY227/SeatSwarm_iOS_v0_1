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
        switch bus.litWindow.map({ $0 == 0 ? Side.left : .right }) ?? segment.side {
        case .left: source = Art.planSize.height - 172
        case .right: source = 172
        default: source = Art.planCenter.y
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
    var previewSize: CGFloat { 0.58 + lead * 0.42 }
}
