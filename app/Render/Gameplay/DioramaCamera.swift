import SpriteKit
import UIKit

/// Coordinates stay in the ship's local frame. Pinch and automatic focus both
/// move one render camera, leaving the seat graph and replay clock untouched.
final class DioramaCamera {
    private let lens = SKCameraNode()
    private var home = CGPoint.zero
    private var margins = CGSize.zero
    private var manual: CGFloat = 1
    private var manualCenter = CGPoint.zero
    private var pinchOrigin = CGPoint.zero
    private var pinchScale: CGFloat = 1
    private var focused = false
    private(set) var establishing = false
    var zoom: CGFloat { 1 / lens.xScale }
    var opacity: CGFloat { 0.18 - min(1, max(0, (zoom - 1) / 0.55)) * 0.1 }

    func install(in scene: SKScene) {
        scene.addChild(lens)
        scene.camera = lens
    }

    func layout(_ size: CGSize, root: SKNode) -> CGFloat {
        let view = root.scene?.view
        let insets = view?.safeAreaInsets ?? .zero
        let safe = CGRect(
            x: insets.left, y: insets.bottom,
            width: max(1, size.width - insets.left - insets.right),
            height: max(1, size.height - insets.bottom - insets.top))
        let tablet = view?.traitCollection.userInterfaceIdiom == .pad
        let ratio: CGFloat = tablet ? 0.50 : (size.width <= 700 ? 0.66 : 0.61)
        let unit = max(0.05, min(safe.width * ratio / Art.size.width, safe.height * 0.79 / Art.size.height))
        root.setScale(unit)
        let offset = min(safe.height * 0.058, max(0, (safe.height - unit * Art.size.height) / 2))
        root.position = CGPoint(
            x: safe.midX - Art.center.x * unit, y: safe.midY - offset - Art.center.y * unit)
        let next = CGPoint(x: size.width / 2, y: size.height / 2)
        let limit = CGSize(width: safe.width, height: safe.height)
        if next != home || limit != margins {
            let wide = establishing
            home = next
            margins = limit
            reset()
            if wide { establish(reduced: false) }
        }
        return unit
    }

    func reset() {
        lens.removeAllActions()
        lens.position = home
        lens.setScale(1)
        establishing = false
        focused = false
        manual = 1
        manualCenter = home
    }

    func capture(zoom: CGFloat) {
        reset()
        manual = max(0.65, min(1.8, zoom))
        lens.setScale(1 / manual)
    }

    func establish(reduced: Bool) {
        reset()
        guard !reduced else { return }
        establishing = true
        lens.setScale(1 / 0.65)
        let glide = SKAction.scale(to: 1, duration: 1.85)
        glide.timingMode = .easeInEaseOut
        lens.run(.sequence([.wait(forDuration: 0.40), glide])) { [weak self] in
            self?.establishing = false
        }
    }

    func skip() {
        if establishing { reset() }
    }

    private func clamped(_ proposed: CGPoint, root: SKNode, factor: CGFloat) -> CGPoint {
        let x = max(0, Art.size.width * root.xScale * 0.58 - margins.width / (2 * factor))
        let y = max(0, Art.size.height * root.yScale * 0.58 - margins.height / (2 * factor))
        return home.adding(max(-x, min(x, proposed.x - home.x)), max(-y, min(y, proposed.y - home.y)))
    }

    func pinch(scale: CGFloat, at point: CGPoint, began: Bool, root: SKNode) {
        guard !establishing else { return }
        let delta = CGPoint(x: point.x - home.x, y: home.y - point.y)
        if began {
            lens.removeAllActions()
            focused = false
            pinchScale = zoom
            pinchOrigin = lens.position.adding(delta.x / zoom, delta.y / zoom)
        }
        manual = min(1.8, max(1, pinchScale * scale))
        let requested = pinchOrigin.adding(-delta.x / manual, -delta.y / manual)
        manualCenter = clamped(requested, root: root, factor: manual)
        lens.setScale(1 / manual)
        lens.position = manualCenter
    }

    func update(root: SKNode, focus: CGPoint?, pending: Bool, reduced: Bool) {
        guard !establishing else { return }
        if let focus, !focused {
            focused = true
            let scale: CGFloat = max(manual, reduced ? 1.3 : 1.55)
            let aim = root.position.adding(focus.x * root.xScale, focus.y * root.yScale)
            let point = clamped(aim, root: root, factor: scale)
            move(scale, to: point, duration: reduced ? 0 : 0.18)
        } else if focus == nil && focused && !pending {
            focused = false
            move(manual, to: manualCenter, duration: reduced ? 0 : 0.45)
        }
    }

    private func move(_ scale: CGFloat, to point: CGPoint, duration: TimeInterval) {
        lens.removeAllActions()
        if duration == 0 {
            lens.setScale(1 / scale)
            lens.position = point
            return
        }
        let pan = SKAction.move(to: point, duration: duration)
        let zoom = SKAction.scale(to: 1 / scale, duration: duration)
        for action in [pan, zoom] {
            if focused {
                action.timingFunction = { t in 1 - (1 - t) * (1 - t) * (1 - t) }
            } else {
                action.timingMode = .easeInEaseOut
            }
        }
        lens.run(.group([pan, zoom]))
    }
}
