import SpriteKit
import UIKit

/// All placement uses the final projected rider positions. These are ordinary
/// sprites under the same aperture as the cabin, including while pinching.
final class RiderSigns {
    var mode: SignMode = .always
    var graceUntil = 0
    private(set) var pulseCount = 0

    func accent(_ rider: Species, worse: Bool, delay: TimeInterval, duration: TimeInterval, reduced: Bool) {
        if !worse && duration == 0.60 { pulseCount += 1 }
        signs[rider.rawValue].accent(worse: worse, delay: delay, duration: duration, reduced: reduced)
    }

    var reading: RuleReadout?
    private(set) var positions = [Species: CGRect]()
    private(set) var offscreen = [Species]()
    var visibleRiders: [Species] { Species.allCases.filter { positions[$0] != nil } }
    var frames: [CGRect] { visibleRiders.compactMap { positions[$0] } }
    private let cache = SignCache()
    var recomputations: Int { cache.recomputations }
    private struct Still: Equatable {
        let seating: UInt64
        let satisfied: UInt64
        let focus: Species?
        let mode: SignMode
        let frame: CGRect
        let center: CGPoint
        let scale: CGFloat
        let reduced: Bool
    }

    private var still: Still?
    private var settledLines = [(Species, [RuleLine])]()
    var markerUpdate: (([OffscreenMarker], CGRect, Bool) -> Void)? {
        didSet { still = nil }
    }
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
        still = nil
        settledLines.removeAll(keepingCapacity: true)
        graceUntil = 0
        positions.removeAll(keepingCapacity: true)
        offscreen.removeAll(keepingCapacity: true)
        for bubble in signs { bubble.reset() }
    }

    static func prewarm(_ glyphs: Set<RuleGlyph>) -> [SKTexture] {
        WishCell.prewarm(glyphs) + [RiderBubble.overflow]
    }

    static func preparedGlyph(_ glyph: RuleGlyph) -> SKTexture? {
        WishCell.masters[glyph]
    }

    func draw(
        _ bus: State, cabin: Cabin, lift: Lift?, focus: Species?, time: CGFloat, reduced: Bool
    ) {
        let span = ClarityTiming.begin("sign")
        defer { span.end() }
        let root = cabin.root
        let play = cabin.playFrame
        let display = override ?? mode
        guard display != .off, let scene = root.scene, let view = scene.view,
            play.width > 54, play.height > 22
        else {
            still = nil
            positions.removeAll(keepingCapacity: true)
            offscreen.removeAll(keepingCapacity: true)
            for sign in signs { sign.node.isHidden = true }
            markerUpdate?([], play, reduced)
            return
        }
        let current =
            reading
            ?? RuleReadout(
                bus, selected: lift?.rider ?? focus, target: lift?.target, inFlight: lift != nil)
        let scale = root.xScale * cabin.zoom
        // Idle animation only changes the bubble paint. Preserve projection,
        // indicator positions and hit geometry until a relevant input changes.
        let grace = bus.tick < graceUntil && lift == nil && bus.swaps.isEmpty
        if lift == nil && bus.swaps.isEmpty && !cabin.passengers.contains(where: { $0.arrival != nil }) {
            let key = Still(
                seating: bus.seating.key, satisfied: current.satisfiedMask, focus: focus, mode: display,
                frame: play, center: scene.camera?.position ?? .zero, scale: scale, reduced: reduced)
            if key == still {
                for (who, lines) in settledLines {
                    signs[who.rawValue].show(lines, time: time, reduced: reduced, grace: grace)
                }
                return
            }
            still = key
        } else {
            still = nil
        }
        positions.removeAll(keepingCapacity: true)
        offscreen.removeAll(keepingCapacity: true)
        settledLines.removeAll(keepingCapacity: true)
        let body = Int(ceil(236 * scale))
        let size = SignLayout.height(for: body, tablet: view.traitCollection.userInterfaceIdiom == .pad)
        let viewport = Viewport(width: Int(play.width), height: Int(play.height))
        var visible = [(Species, [RuleLine])]()
        var anchors = [SignAnchor]()
        var targets = [MarkerTarget]()
        for who in bus.stage.cast {
            let puppet = cabin.passenger(who)
            guard !puppet.body.isHidden, let seat = bus.seating.seat(of: who) else { continue }
            // A breathing pose should not force eight new placements. Where a
            // rider moves between seats, follow its actual position instead.
            let moving =
                lift?.rider == who || puppet.arrival != nil || bus.swaps.contains { $0.move.touches(who) }
            let origin = moving ? puppet.body.position : cabin.feet(seat)
            let foot = scene.convertPoint(toView: root.convert(origin, to: scene))
            let x = Int(floor(foot.x - play.minX))
            let y = Int(floor(foot.y - play.minY - 112 * scale))
            let unhappy = bus.rules(who).contains { $0.need && !bus.satisfied($0.preference, for: who) }
            let target = MarkerTarget(rider: who, x: x, y: y, unhappy: unhappy)
            if !viewport.includes(target) {
                if unhappy { targets.append(target) }
                continue
            }
            let lines = current.signs(for: who, mode: display)
            visible.append((who, lines))
            anchors.append(
                SignAnchor(x: x, foot: Int((foot.y - play.minY).rounded()), height: body, count: lines.count))
        }
        let boxes = cache.place(anchors, width: viewport.width, height: viewport.height, size: size)
        for (i, box) in boxes.enumerated() {
            let (who, lines) = visible[i]
            guard box.area > 0 else {
                if !lines.isEmpty
                    && bus.rules(who).contains(where: { $0.need && !bus.satisfied($0.preference, for: who) })
                {
                    let cut = anchors[i].x < viewport.width / 2 ? -1 : viewport.width
                    targets.append(MarkerTarget(rider: who, x: cut, y: 0, unhappy: true))
                }
                continue
            }
            let rect = CGRect(
                x: play.minX + CGFloat(box.x), y: play.minY + CGFloat(box.y),
                width: CGFloat(box.width), height: CGFloat(box.height))
            positions[who] = rect
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let bubble = signs[who.rawValue]
            bubble.node.position = root.convert(scene.convertPoint(fromView: center), from: scene)
            bubble.node.setScale(rect.height / (22 * scale))
            if still != nil { settledLines.append((who, lines)) }
            bubble.show(lines, time: time, reduced: reduced, grace: grace)
        }
        for who in Species.allCases {
            let node = signs[who.rawValue].node
            let hidden = positions[who] == nil
            if node.isHidden != hidden { node.isHidden = hidden }
        }
        let safe = view.bounds.inset(by: view.safeAreaInsets)
        let margin = Int(min(play.minX - safe.minX, safe.maxX - play.maxX)) - 13
        let compact = PlayWindow.compact(safe, tablet: view.traitCollection.userInterfaceIdiom == .pad)
        let markers = viewport.markers(for: targets, lane: compact ? 0 : margin)
        offscreen = markers.map(\.rider)
        markerUpdate?(markers, play, reduced)
    }
}

final class RiderBubble {
    let node = SKNode()
    private let cells = [WishCell(), WishCell()]
    private let more = SKSpriteNode(texture: RiderBubble.overflow)
    private let accentLight = SKSpriteNode(texture: Art.light)
    private var accentWindow: (start: CGFloat, duration: CGFloat, worse: Bool, reduced: Bool)?
    private var lastDraw: CGFloat = 0
    private var lineCount: Int?
    // A folded corner with a plus indicates more wishes in the paper note.
    // Keep the in-world mark free of floating numerals.
    fileprivate static let overflow = Art.make(CGSize(width: 32, height: 48)) { c in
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
        accentLight.zPosition = -2
        accentLight.colorBlendFactor = 1
        accentLight.alpha = 0
        accentLight.size = CGSize(width: 62, height: 43)
        node.addChild(accentLight)
        for cell in cells { node.addChild(cell.node) }
        more.size = CGSize(width: 8, height: 12)
        more.position = CGPoint(x: 26, y: 0)
        node.addChild(more)
    }
    func reset() {
        node.isHidden = true
        lineCount = nil
        accentWindow = nil
        node.zRotation = 0
        accentLight.alpha = 0
        for cell in cells { cell.reset() }
    }
    func accent(worse: Bool, delay: TimeInterval, duration: TimeInterval, reduced: Bool) {
        // Store timing values only. No action objects are allocated at landing.
        accentWindow = (lastDraw + CGFloat(delay), CGFloat(duration), worse, reduced)
    }

    func show(_ lines: [RuleLine], time: CGFloat, reduced: Bool, grace: Bool = false) {
        lastDraw = time
        if let accent = accentWindow {
            let t = (time - accent.start) / max(0.001, accent.duration)
            let still = reduced || accent.reduced
            if t >= 0 && t < 1 {
                accentLight.color = accent.worse ? Art.coral : Art.gold
                accentLight.alpha = still ? 0.94 : 0.24 + 0.76 * sin(.pi * t)
                node.zRotation = accent.worse && !still ? sin(t * .pi * 2) * 0.15 : 0
            } else {
                accentLight.alpha = 0
                node.zRotation = 0
                if t >= 1 { accentWindow = nil }
            }
        }
        if lineCount != lines.count {
            lineCount = lines.count
            more.isHidden = lines.count <= 2
            for (i, cell) in cells.enumerated() {
                cell.node.isHidden = !lines.indices.contains(i)
                guard lines.indices.contains(i) else { continue }
                let offset: CGFloat = lines.count <= 1 ? 0 : (i == 0 ? -12 : 12)
                cell.node.position.x = offset - (lines.count > 2 ? 4 : 0)
            }
        }
        for i in cells.indices where lines.indices.contains(i) {
            cells[i].show(lines[i], time: time, reduced: reduced, grace: grace)
        }
    }
}

private final class WishCell {
    private struct Style: Hashable {
        let status: RuleStatus
        let preview: Bool
    }

    fileprivate static var masters = [RuleGlyph: SKTexture]()
    private static var rims = [Style: SKTexture]()
    private static var badges = [Style: SKTexture]()
    let node = SKNode()
    private let halo = SKSpriteNode(texture: Art.light)
    private let rim = SKSpriteNode()
    private let icon = SKSpriteNode()
    private let badge = SKSpriteNode()
    private var shown: RuleLine?
    private var priorGrace = false
    private var changedAt: CGFloat?
    private var settledReduced: Bool?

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
        settledReduced = nil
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

    static func prewarm(_ icons: Set<RuleGlyph>) -> [SKTexture] {
        for glyph in icons where masters[glyph] == nil {
            masters[glyph] = SKTexture(image: RuleArt.icon(glyph))
        }
        for status in [RuleStatus.pending, .satisfied, .violated] {
            for preview in [false, true] {
                let style = Style(status: status, preview: preview)
                if rims[style] == nil {
                    rims[style] = outline(style)
                    badges[style] = SKTexture(image: RuleArt.badge(status, preview: preview))
                }
            }
        }
        return icons.compactMap { masters[$0] } + Array(rims.values) + Array(badges.values)
    }

    func show(_ line: RuleLine, time: CGFloat, reduced: Bool, grace: Bool) {
        let tentative = grace && !line.preview && line.status == .violated
        if shown != line || priorGrace != tentative {
            priorGrace = tentative
            let style = Style(status: tentative ? .pending : line.status, preview: line.preview)
            guard let glyph = Self.masters[line.glyph], let outline = Self.rims[style],
                let mark = Self.badges[style]
            else {
                Art.missed()
                assertionFailure("Missing prepared sign")
                return
            }
            icon.texture = glyph
            rim.texture = outline
            badge.texture = mark
            changedAt = shown == nil || line.preview ? nil : time
            settledReduced = nil
            shown = line
        }
        let met = line.status == .satisfied
        let age = changedAt.map { max(0, time - $0) } ?? 1
        // Only an unresolved wish keeps moving once the halo and badge settle.
        let settled = age >= 0.30 && settledReduced == reduced
        let wobble = line.status == .violated && !line.preview && !reduced && !tentative
        if wobble || !settled {
            node.zRotation = wobble ? sin(4 * .pi * time) * .pi / 120 : 0
        }
        guard !settled else { return }
        settledReduced = age >= 0.30 ? reduced : nil
        halo.alpha = met ? 0.88 * max(0, 1 - age / 0.30) : 0
        // Update the semantic mark immediately. The squash and follow-through
        // are visual only and do not delay the newly committed answer.
        let squash = reduced ? 0 : 0.26 * sin(min(1, age / 0.08) * .pi)
        let rise = reduced || !met ? 0 : 0.22 * sin(min(1, max(0, age - 0.08) / 0.12) * .pi)
        badge.xScale = 1 + squash * 0.3 + rise
        badge.yScale = 1 - squash + rise
    }
}
