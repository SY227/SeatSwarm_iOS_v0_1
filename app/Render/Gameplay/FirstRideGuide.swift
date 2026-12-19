import SpriteKit
import UIKit

/// A shared world transform keeps the teaching trail attached to the cushions
/// while panning or zooming. Only Stop 1 installs it. No actions own the clock.
final class FirstRideGuide {
    private let layer = SKNode()
    private var dots = [SKSpriteNode]()
    private let target = SKSpriteNode()
    private let mum = SKSpriteNode()
    private let paw = SKSpriteNode()
    private let ghost = SKSpriteNode()
    private var start = CGPoint.zero
    private var end = CGPoint.zero
    private var lastMum = CGPoint.zero
    private var bend: CGFloat = 0
    private var lastStill: Bool?
    private var lastHover = false
    private var shownAt: CGFloat = 0
    private(set) var dragging = false
    var isShowing: Bool { layer.parent != nil && !layer.isHidden }

    func prepare(in root: SKNode) {
        guard layer.parent == nil else { return }
        layer.zPosition = 51
        layer.isHidden = true
        root.addChild(layer)
        for rim in [target, mum] {
            rim.texture = RiderFeel.guideRing
            rim.colorBlendFactor = 1
            rim.size = CGSize(width: 248, height: 213)
            layer.addChild(rim)
        }
        mum.color = Art.gold
        for _ in 0..<13 {
            let dot = layer.sprite(RiderFeel.guideDot, Art.teal, 25, 25, 1)
            _ = dot.sprite(RiderFeel.guideDot, Art.cream, 16, 16, 1)
            dots.append(dot)
        }
        paw.texture = RiderFeel.guidePaw
        paw.size = CGSize(width: 91, height: 91)
        paw.zPosition = 3
        layer.addChild(paw)
        ghost.texture = Prewarm.castTexture(.duckling, smiling: true)
        ghost.size = CGSize(width: 184, height: 184)
        ghost.alpha = 0.62
        ghost.zPosition = 3
        layer.addChild(ghost)
    }

    func hide() {
        if !layer.isHidden { layer.isHidden = true }
        dragging = false
    }

    private func point(_ progress: CGFloat) -> CGPoint {
        start.mixed(end, progress).adding(bend * 4 * progress * (1 - progress), 0)
    }

    func show(_ guide: GuidedRide, in cabin: Cabin, time: CGFloat, reduced: Bool) {
        guard guide.visible, let from = guide.source, let to = guide.target, let parent = guide.mum else {
            hide()
            return
        }
        let a = cabin.head(from)
        let b = cabin.head(to)
        let c = cabin.head(parent)
        let moved = a != start || b != end || c != lastMum
        let changed = moved || layer.isHidden || reduced != lastStill || lastHover != guide.hovering
        dragging = guide.step == .dragging
        if moved {
            start = a
            end = b
            lastMum = c
            // Bow around Mum's face rather than obscuring the neighbouring rider.
            bend = c.x < Art.planCenter.x ? -158 : 158
            for i in dots.indices { dots[i].position = point(CGFloat(i + 1) / CGFloat(dots.count + 1)) }
            mum.position = c
            target.position = b
            ghost.position = b.adding(43, -14)
        }
        if changed {
            if moved || layer.isHidden { shownAt = time }
            lastStill = reduced
            lastHover = guide.hovering
            target.color = guide.hovering ? .white : Art.gold
            paw.isHidden = reduced
            ghost.isHidden = !reduced
            layer.isHidden = false
        }
        if reduced && !changed { return }
        let phase = ((time - shownAt) / 1.6).truncatingRemainder(dividingBy: 1)
        let pulse = reduced ? 0.5 : 0.5 - 0.5 * cos(phase * 2 * .pi)
        target.alpha = guide.hovering ? 1 : 0.66 + 0.27 * pulse
        target.setScale(guide.hovering ? 1.10 : 0.96 + 0.07 * pulse)
        mum.alpha = 0.58 + 0.26 * pulse
        mum.setScale(0.96 + 0.07 * pulse)
        if !reduced {
            paw.position = point(phase * phase * (3 - 2 * phase))
            paw.alpha = 0.36 + 0.64 * sin(phase * .pi)
        }
    }
}
