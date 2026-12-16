import SpriteKit
import UIKit

/// All placement uses the final projected rider positions. These are ordinary
/// sprites under the same aperture as the cabin, including while pinching.
final class RiderSigns {
    var mode: SignMode = .always
    var reading: RuleReadout?
    private(set) var frames: [CGRect] = []
    private let signs = Species.allCases.map { _ in RiderBubble() }
    private let override: SignMode? = {
        let args = ProcessInfo.processInfo.arguments
        guard let option = args.firstIndex(of: "-signs"), args.indices.contains(option + 1) else {
            return nil
        }
        return SignMode(rawValue: args[option + 1])
    }()

    func install(in root: SKNode) {
        for bubble in signs { root.addChild(bubble.node) }
        reset()
    }

    func reset() {
        reading = nil
        frames.removeAll(keepingCapacity: true)
        for bubble in signs { bubble.reset() }
    }

    func draw(
        _ bus: State, cabin: Cabin, lift: Lift?, focus: Species?, time: CGFloat, reduced: Bool
    ) {
        let root = cabin.root
        let play = cabin.playFrame
        frames.removeAll(keepingCapacity: true)
        for sign in signs { sign.node.isHidden = true }
        let display = override ?? mode
        guard display != .off, let scene = root.scene, scene.view != nil, play.width > 54, play.height > 22
        else { return }
        let current =
            reading
            ?? RuleReadout(
                bus, selected: lift?.rider ?? focus, target: lift?.target, inFlight: lift != nil)
        let scale = root.xScale * cabin.zoom
        let size = min(34, max(22, Int((scale * 94).rounded())))
        var visible: [(RiderBubble, [RuleLine])] = []
        var anchors = [SignAnchor]()
        for who in bus.stage.cast {
            let puppet = cabin.passenger(who)
            guard !puppet.body.isHidden, bus.seating.seat(of: who) != nil else { continue }
            let foot = scene.convertPoint(toView: root.convert(puppet.body.position, to: scene))
            let body = 443 * abs(puppet.body.yScale) * scale
            let center = foot.adding(0, -body * 0.56)
            guard play.contains(center) else { continue }
            let lines = current.signs(for: who, mode: display)
            visible.append((signs[who.rawValue], lines))
            anchors.append(
                SignAnchor(
                    x: Int((foot.x - play.minX).rounded()), foot: Int((foot.y - play.minY).rounded()),
                    height: Int(body.rounded()), count: lines.count))
        }
        let boxes = SignLayout.place(anchors, width: Int(play.width), height: Int(play.height), size: size)
        for (i, box) in boxes.enumerated() where box.area > 0 {
            let (bubble, lines) = visible[i]
            let rect = CGRect(
                x: play.minX + CGFloat(box.x), y: play.minY + CGFloat(box.y),
                width: CGFloat(box.width), height: CGFloat(box.height))
            frames.append(rect)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            bubble.node.position = root.convert(scene.convertPoint(fromView: center), from: scene)
            bubble.node.setScale(rect.height / (22 * scale))
            bubble.node.isHidden = false
            bubble.show(lines, time: time, reduced: reduced)
        }
    }
}

private final class RiderBubble {
    let node = SKNode()
    private let cells = [WishCell(), WishCell()]
    private let more = SKSpriteNode(texture: RiderBubble.overflow)
    // A folded corner with a plus indicates more wishes in the paper note.
    // Keep the in-world mark free of floating numerals.
    private static let overflow = Art.make(CGSize(width: 32, height: 48)) { c in
        let r = CGRect(x: 0, y: 0, width: 32, height: 48)
        c.setFillColor(Art.ivory.cgColor)
        c.addPath(UIBezierPath(roundedRect: r, cornerRadius: 12).cgPath)
        c.fillPath()
        c.setStrokeColor(Art.teal.cgColor)
        c.setLineWidth(5)
        c.move(to: CGPoint(x: 5, y: 24))
        c.addLine(to: CGPoint(x: 27, y: 24))
        c.move(to: CGPoint(x: 16, y: 13))
        c.addLine(to: CGPoint(x: 16, y: 35))
        c.strokePath()
    }

    init() {
        node.zPosition = 76
        for cell in cells { node.addChild(cell.node) }
        more.size = CGSize(width: 8, height: 12)
        more.position = CGPoint(x: 26, y: 0)
        node.addChild(more)
    }
    func reset() {
        node.isHidden = true
        for cell in cells { cell.reset() }
    }
    func show(_ lines: [RuleLine], time: CGFloat, reduced: Bool) {
        more.isHidden = lines.count <= 2
        for (i, cell) in cells.enumerated() {
            cell.node.isHidden = !lines.indices.contains(i)
            guard !cell.node.isHidden else { continue }
            let offset: CGFloat = lines.count <= 1 ? 0 : (i == 0 ? -12 : 12)
            cell.node.position.x = offset - (more.isHidden ? 0 : 4)
            cell.show(lines[i], time: time, reduced: reduced)
        }
    }
}

private final class WishCell {
    private struct Style: Hashable {
        let status: RuleStatus
        let preview: Bool
    }

    private static var masters = [RuleGlyph: SKTexture]()
    private static var rims = [Style: SKTexture]()
    private static var badges = [Style: SKTexture]()
    let node = SKNode()
    private let halo = SKSpriteNode(texture: Art.light)
    private let rim = SKSpriteNode()
    private let icon = SKSpriteNode()
    private let badge = SKSpriteNode()
    private var shown: RuleLine?
    private var changedAt: CGFloat?

    init() {
        halo.size = CGSize(width: 40, height: 33)
        halo.color = Art.gold
        halo.colorBlendFactor = 1
        halo.blendMode = .add
        halo.zPosition = -1
        rim.size = CGSize(width: 27, height: 22)
        icon.size = CGSize(width: 17, height: 17)
        icon.position = CGPoint(x: -2, y: 0)
        icon.zPosition = 1
        badge.size = CGSize(width: 10, height: 10)
        badge.position = CGPoint(x: 8, y: -5)
        badge.zPosition = 2
        for child in [halo, rim, icon, badge] { node.addChild(child) }
    }

    func reset() {
        shown = nil
        changedAt = nil
    }

    private static func outline(_ style: Style) -> SKTexture {
        Art.make(CGSize(width: 108, height: 88)) { c in
            let r = CGRect(x: 4, y: 4, width: 100, height: 75)
            let bubble = UIBezierPath(roundedRect: r, cornerRadius: 35).cgPath
            c.setFillColor(Art.shadow.withAlphaComponent(0.18).cgColor)
            c.addEllipse(in: CGRect(x: 10, y: 50, width: 89, height: 38))
            c.fillPath()
            c.setFillColor(Art.ivory.cgColor)
            let color = RuleArt.tint(style.status)
            c.setStrokeColor(color.cgColor)
            c.setLineWidth(style.preview ? 4 : 6)
            c.setLineCap(.round)
            if style.status == .pending { c.setLineDash(phase: 0, lengths: [2, 10]) }
            c.addPath(bubble)
            c.drawPath(using: .fillStroke)
            c.setLineDash(phase: 0, lengths: [])
            c.setFillColor(Art.ivory.cgColor)
            c.fillEllipse(in: CGRect(x: 40, y: 75, width: 13, height: 12))
        }
    }

    func show(_ line: RuleLine, time: CGFloat, reduced: Bool) {
        if shown != line {
            if shown?.glyph != line.glyph {
                if Self.masters[line.glyph] == nil {
                    Self.masters[line.glyph] = SKTexture(image: RuleArt.icon(line.glyph))
                }
                icon.texture = Self.masters[line.glyph]
            }
            let style = Style(status: line.status, preview: line.preview)
            if Self.rims[style] == nil {
                Self.rims[style] = Self.outline(style)
                Self.badges[style] = SKTexture(image: RuleArt.badge(line.status, preview: line.preview))
            }
            rim.texture = Self.rims[style]
            badge.texture = Self.badges[style]
            changedAt = shown == nil || line.preview ? nil : time
            shown = line
        }
        let met = line.status == .satisfied
        let age = changedAt.map { max(0, time - $0) } ?? 1
        halo.alpha = met ? 0.88 * max(0, 1 - age / 0.30) : 0
        let wobble = line.status == .violated && !line.preview && !reduced
        node.zRotation = wobble ? sin(4 * .pi * time) * .pi / 120 : 0
        // Update the semantic mark immediately. The squash and follow-through
        // are visual only and do not delay the newly committed answer.
        let squash = reduced ? 0 : 0.26 * sin(min(1, age / 0.08) * .pi)
        let rise = reduced || !met ? 0 : 0.22 * sin(min(1, max(0, age - 0.08) / 0.12) * .pi)
        badge.xScale = 1 + squash * 0.3 + rise
        badge.yScale = 1 - squash + rise
    }
}
