import SpriteKit
import UIKit

/// Shared UIKit coordinates. The landscape paper margins stay put during
/// pinches, drags and scene transitions. Only scenery bleeds behind them.
struct PlayWindow {
    let top: CGRect
    let left: CGRect
    let right: CGRect
    let frame: CGRect
    let unit: CGFloat

    static func compact(_ safe: CGRect, tablet: Bool) -> Bool {
        tablet && safe.width < 600 && safe.height >= 430
    }

    init(safe: CGRect, tablet: Bool) {
        let ratio: CGFloat = tablet ? 0.66 : (safe.width <= 700 ? 0.66 : 0.61)
        let topHeight: CGFloat = 54
        let edge: CGFloat = 5
        let pad: CGFloat = 8
        top = CGRect(x: safe.minX, y: safe.minY, width: safe.width, height: topHeight)
        if Self.compact(safe, tablet: tablet) {
            // Use the long axis in narrow Split View. The title keeps its
            // own band and the note can scroll without touching the room.
            let start = top.maxY + 44 + pad
            let footer = min(300, floor(safe.height * 0.34))
            let bottom = safe.maxY - edge - footer
            let width = ceil(safe.width * ratio)
            let height = max(1, bottom - pad - start)
            let paper = min(204, (safe.width - 2 * edge - pad) / 2)
            let roomHeight = min(height, width * Art.planSize.height / Art.planSize.width * 1.8)
            let y = max(start, min(safe.midY - roomHeight / 2, bottom - pad - roomHeight))
            frame = CGRect(x: safe.midX - width / 2, y: y, width: width, height: roomHeight)
            left = CGRect(x: safe.minX + edge, y: bottom, width: paper, height: footer)
            right = CGRect(x: safe.maxX - edge - paper, y: bottom, width: paper, height: footer)
            unit = max(0.05, min(width / Art.planSize.width, height / Art.planSize.height))
            return
        }
        let first = safe.minY + topHeight + pad
        let last = safe.maxY - edge
        let depth = max(1, last - first)
        // Limit the clipping aperture as well as the artwork so a pinch
        // cannot make the iPad playfield spill out into its reading columns.
        let width = min(max(1, safe.width - 226), safe.width * ratio)
        let aperture = ceil(width)
        frame = CGRect(x: safe.midX - aperture / 2, y: first, width: aperture, height: depth)
        let side = min(tablet ? 204 : 150, floor((safe.width - aperture) / 2) - edge - pad)
        let rail: CGFloat = 54
        let paper = max(1, depth - rail)
        left = CGRect(x: safe.minX + edge, y: first + rail, width: side, height: paper)
        right = CGRect(x: safe.maxX - side - edge, y: first + rail, width: side, height: paper)
        unit = max(0.05, min(width / Art.planSize.width, depth / Art.planSize.height))
    }
}

/// The roofOff76 projection uses plan-space seats and foreshortened vertical
/// artwork. A fixed viewport clips the room, independently of the scenery.
/// The camera never changes the seat graph or writes to the simulation.
final class DioramaCamera {
    private let lens = SKCameraNode()
    private let room = SKCropNode()
    private let aperture = SKSpriteNode(color: .white, size: .zero)
    private var home = CGPoint.zero
    private var offset = CGPoint.zero
    private var manual: CGFloat = 1
    private var manualCenter = CGPoint.zero
    private var pinchOrigin = CGPoint.zero
    private var pinchScale: CGFloat = 1
    private var focused = false
    private var dragging = false
    private var capturing = false
    private(set) var playFrame = CGRect.zero
    private(set) var establishing = false
    var zoom: CGFloat { 1 / lens.xScale }
    var opacity: CGFloat { 0.18 - min(1, max(0, (zoom - 1) / 0.55)) * 0.1 }

    func install(in scene: SKScene, root: SKNode, backdrop: SKNode) {
        scene.addChild(lens)
        scene.camera = lens
        backdrop.zPosition = -200
        scene.addChild(backdrop)
        scene.addChild(room)
        let arguments = ProcessInfo.processInfo.arguments
        let requested = arguments.firstIndex(of: "-camera").flatMap { arguments.dropFirst($0 + 1).first }
        // Retired camera names and old launch shortcuts use the shipped view.
        let available = ["roofOff76"]
        room.name = requested.flatMap { available.contains($0) ? $0 : nil } ?? available[0]
        room.maskNode = aperture
        room.addChild(root)
    }

    func layout(_ size: CGSize, root: SKNode, backdrop: SKNode) -> CGFloat {
        let view = root.scene?.view
        let safe = CGRect(origin: .zero, size: size).inset(by: view?.safeAreaInsets ?? .zero)
        let window = PlayWindow(safe: safe, tablet: view?.traitCollection.userInterfaceIdiom == .pad)
        let unit = window.unit
        let center = CGPoint(x: window.frame.midX, y: size.height - window.frame.midY)
        root.setScale(unit)
        root.position = center.adding(-Art.planCenter.x * unit, -Art.planCenter.y * unit)
        backdrop.setScale(unit)
        backdrop.position = root.position
        let next = CGPoint(x: size.width / 2, y: size.height / 2)
        if next != home || playFrame != window.frame {
            let wide = establishing
            let fixed = capturing ? zoom : nil
            home = next
            offset = CGPoint(x: center.x - home.x, y: center.y - home.y)
            playFrame = window.frame
            if let fixed {
                capture(zoom: fixed)
            } else if wide {
                establish(reduced: false)
            } else {
                reset()
            }
        }
        return unit
    }

    /// Convert the screen-fixed aperture to the same scene coordinates as the
    /// crop node. Position, scale and mask change together, even during a glide.
    private func apply(_ scale: CGFloat, at point: CGPoint) {
        lens.position = point
        lens.setScale(1 / scale)
        aperture.position = point.adding(offset.x / scale, offset.y / scale)
        aperture.size = CGSize(width: playFrame.width / scale, height: playFrame.height / scale)
    }

    private func centered(_ scale: CGFloat) -> CGPoint {
        home.adding(offset.x * (1 - 1 / scale), offset.y * (1 - 1 / scale))
    }

    func reset() {
        lens.removeAllActions()
        apply(1, at: home)
        establishing = false
        focused = false
        dragging = false
        capturing = false
        manual = 1
        manualCenter = home
    }

    func capture(zoom: CGFloat) {
        reset()
        capturing = true
        manual = max(0.65, min(1.8, zoom))
        manualCenter = centered(manual)
        apply(manual, at: manualCenter)
    }

    func establish(reduced: Bool) {
        reset()
        guard !reduced else { return }
        establishing = true
        apply(0.85, at: centered(0.85))
        move(1, to: home, duration: 1.1)
    }

    func skip() {
        if establishing { reset() }
    }

    private func clamped(_ proposed: CGPoint, root: SKNode, factor: CGFloat) -> CGPoint {
        let x = max(0, Art.planSize.width * root.xScale * 0.58 - playFrame.width / (2 * factor))
        let y = max(0, Art.planSize.height * root.yScale * 0.58 - playFrame.height / (2 * factor))
        let center = centered(factor)
        return center.adding(
            max(-x, min(x, proposed.x - center.x)), max(-y, min(y, proposed.y - center.y)))
    }

    func pan(to target: CGPoint, root: SKNode, reduced: Bool) {
        guard !establishing else { return }
        focused = false
        dragging = false
        manual = zoom
        manualCenter = root.position.adding(
            target.x * root.xScale - offset.x / manual, target.y * root.yScale - offset.y / manual)
        move(manual, to: manualCenter, duration: reduced ? 0 : 0.25, easeOut: true)
    }

    func pinch(scale: CGFloat, at point: CGPoint, began: Bool, root: SKNode) {
        guard !establishing else { return }
        let delta = CGPoint(x: point.x - home.x, y: home.y - point.y)
        if began {
            lens.removeAllActions()
            focused = false
            dragging = false
            pinchScale = zoom
            pinchOrigin = lens.position.adding(delta.x / zoom, delta.y / zoom)
        }
        manual = min(1.8, max(0.85, pinchScale * scale))
        let requested = pinchOrigin.adding(-delta.x / manual, -delta.y / manual)
        manualCenter = clamped(requested, root: root, factor: manual)
        apply(manual, at: manualCenter)
    }

    func update(root: SKNode, focus: CGPoint?, pending: Bool, reduced: Bool, seatSize: CGFloat) {
        guard !establishing, !capturing else { return }
        defer { dragging = focus != nil }
        if let focus, !dragging, seatSize * manual < 56, !reduced {
            focused = true
            let scale: CGFloat = max(manual, 1.55)
            let aim = root.position.adding(
                focus.x * root.xScale - offset.x / scale, focus.y * root.yScale - offset.y / scale)
            move(scale, to: clamped(aim, root: root, factor: scale), duration: 0.18)
        } else if focus == nil && focused && !pending {
            focused = false
            move(manual, to: manualCenter, duration: reduced ? 0 : 0.45)
        }
    }

    private func move(_ scale: CGFloat, to point: CGPoint, duration: TimeInterval, easeOut: Bool = false) {
        lens.removeAllActions()
        if duration == 0 {
            apply(scale, at: point)
            return
        }
        let start = lens.position
        let initial = zoom
        let glide = SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let t = min(1, elapsed / CGFloat(duration))
            let u = (self.focused || easeOut) ? 1 - (1 - t) * (1 - t) * (1 - t) : t * t * (3 - 2 * t)
            self.apply(initial + (scale - initial) * u, at: start.mixed(point, u))
        }
        lens.run(glide) { [weak self] in
            self?.apply(scale, at: point)
            self?.establishing = false
        }
    }
}
