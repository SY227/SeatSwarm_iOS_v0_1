import UIKit

/// The margin views redraw only when their presentation changes. They never inspect a mutable session.
@MainActor enum Stationery {
    static let toast = UIColor(red: 0.55, green: 0.30, blue: 0.16, alpha: 1)
    static let ink = UIColor(red: 0.24, green: 0.16, blue: 0.13, alpha: 1)
    static let teal = UIColor(red: 0.04, green: 0.37, blue: 0.36, alpha: 1)
    static let pine = UIColor(red: 0.04, green: 0.46, blue: 0.30, alpha: 1)
    static let red = UIColor(red: 0.78, green: 0.21, blue: 0.14, alpha: 1)
    static let paper = UIColor(red: 1, green: 0.977, blue: 0.9, alpha: 1)

    static func font(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let face = UIFont.systemFont(ofSize: size, weight: weight)
        return UIFont(descriptor: face.fontDescriptor.withDesign(.rounded) ?? face.fontDescriptor, size: size)
    }

    static func fill(_ shape: UIBezierPath, _ color: UIColor, rim: UIColor? = nil, width: CGFloat = 1) {
        color.setFill()
        shape.fill()
        if let rim {
            rim.setStroke()
            shape.lineWidth = width
            shape.stroke()
        }
    }

    static func parchment(_ edge: UIBezierPath, in rect: CGRect, context: CGContext) {
        let shade = ink.withAlphaComponent(0.40)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 1), blur: 2, color: shade.cgColor)
        fill(edge, paper, rim: toast, width: 1.5)
        context.restoreGState()
        context.saveGState()
        edge.addClip()
        if let wash = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [paper.cgColor, Art.ivory.cgColor, Art.cream.cgColor] as CFArray,
            locations: [0, 0.7, 1])
        {
            context.drawLinearGradient(
                wash, start: CGPoint(x: rect.minX, y: rect.minY),
                end: CGPoint(x: rect.maxX, y: rect.maxY), options: [])
        }
        context.setFillColor(toast.withAlphaComponent(0.08).cgColor)
        for i in 0..<Int(rect.height * 2) {
            let x = CGFloat((i * 97) % 173) * rect.width / 173
            let y = CGFloat((i * 67) % 131) * rect.height / 131
            context.fillEllipse(in: CGRect(x: x, y: y, width: 1.5, height: 0.7))
        }
        context.restoreGState()
    }

    static func squash(_ view: UIView, beat: TimeInterval, follow: Bool) {
        let motion = CAKeyframeAnimation(keyPath: "transform.scale.y")
        if follow {
            motion.duration = beat + 0.12
            motion.values = [1, 0.74, 1.1, 1]
            motion.keyTimes = [0, 0.4, 0.68, 1]
        } else {
            motion.duration = beat
            motion.values = [1, 0.74, 1]
        }
        view.layer.add(motion, forKey: "anticipation")
    }
}

/// Draw the check and cross as paths so they retain different silhouettes with colour filters.
private final class WishCheck: UIView {
    var line: RuleLine? { didSet { setNeedsDisplay() } }

    override func draw(_ rect: CGRect) {
        guard let line else { return }
        let box = UIBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), cornerRadius: 3.1)
        let positive = line.status == .satisfied
        let showMark = positive || (line.status == .violated && line.need)
        let tint = showMark ? (positive ? Stationery.pine : Stationery.red) : Stationery.toast
        if !line.need { box.setLineDash([2, 2], count: 2, phase: 0) }
        let filled = positive && !line.preview
        Stationery.fill(box, filled ? tint : Stationery.paper, rim: tint, width: 1.45)
        guard showMark else { return }
        let pen = UIBezierPath()
        pen.lineCapStyle = .round
        pen.lineJoinStyle = .round
        pen.lineWidth = line.preview ? 1.45 : 2.15
        if positive {
            pen.move(to: CGPoint(x: 4, y: 8))
            pen.addLine(to: CGPoint(x: 6.7, y: 11))
            pen.addLine(to: CGPoint(x: 12, y: 4.8))
        } else {
            for y: CGFloat in [4.8, 11.2] {
                pen.move(to: CGPoint(x: 4.8, y: y))
                pen.addLine(to: CGPoint(x: 11.2, y: 16 - y))
            }
        }
        if line.preview {
            pen.lineWidth = 2.5
            tint.setStroke()
            pen.stroke()
            pen.lineWidth = 0.8
        }
        (filled || line.preview ? Stationery.paper : tint).setStroke()
        pen.stroke()
    }
}

private final class WishRow: UIView {
    private let icon = UIImageView()
    private let check = WishCheck()
    private let copy = UILabel()
    private let rule = UIView()

    init() {
        super.init(frame: .zero)
        icon.contentMode = .scaleAspectFit
        check.isOpaque = false
        check.backgroundColor = .clear
        copy.numberOfLines = 0
        copy.textColor = Stationery.ink
        rule.backgroundColor = Stationery.toast.withAlphaComponent(0.22)
        for item in [icon, check, copy, rule] { addSubview(item) }
    }
    required init?(coder: NSCoder) { nil }

    func configure(_ line: RuleLine, animated: Bool) {
        if check.line?.glyph != line.glyph { icon.image = RuleArt.icon(line.glyph) }
        let changed = check.line?.status != line.status
        check.line = line
        copy.text = line.text
        if animated && changed { Stationery.squash(check, beat: 0.08, follow: line.status == .satisfied) }
    }

    /// At phone widths the checkbox sits on the lower edge of its icon.
    func arrange(y: CGFloat, width: CGFloat, size: CGFloat, compact: Bool) -> CGFloat {
        copy.font = Stationery.font(size, .medium)
        copy.isHidden = compact
        let paired = compact || width >= 119
        let left: CGFloat = paired ? 42 : 26
        let room = max(1, width - left - 1)
        let lines = compact ? 0 : ceil(copy.sizeThatFits(CGSize(width: room, height: 1000)).height)
        let h = max(lines + 10, paired ? 31 : 44)
        frame = CGRect(x: 0, y: y, width: width, height: h)
        copy.frame = CGRect(x: left, y: (h - lines) / 2, width: room, height: lines)
        if paired {
            let x = compact ? (width - 37) / 2 : 2
            check.frame = CGRect(x: x, y: (h - 16) / 2, width: 16, height: 16)
            icon.frame = CGRect(x: x + 18, y: (h - 20) / 2, width: 20, height: 20)
        } else {
            icon.frame = CGRect(x: 1, y: h / 2 - 18, width: 21, height: 21)
            check.frame = CGRect(x: 8, y: h / 2, width: 16, height: 16)
        }
        rule.frame = CGRect(x: 4, y: h - 0.5, width: width - 8, height: 0.5)
        return h
    }
}

final class RideNote: UIView {
    private var reading: RuleReadout?
    private var lane = CGRect.zero
    private var headerEnd: CGFloat = 0
    private let portrait = UIImageView()
    private let name = UILabel()
    private let role = UILabel()
    private let sheet = UIScrollView()
    private let cue = UILabel()
    private var rows: [WishRow] = []
    private var expanded = false
    private lazy var narration = UIAccessibilityElement(accessibilityContainer: self)
    private lazy var reveal = UITapGestureRecognizer(target: self, action: #selector(toggleCopy))

    init() {
        super.init(frame: .zero)
        clipsToBounds = true
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
        accessibilityIdentifier = "ride.note"
        isAccessibilityElement = false
        accessibilityContainerType = .semanticGroup
        narration.accessibilityTraits = .staticText
        accessibilityElements = [narration]
        addGestureRecognizer(reveal)
        portrait.contentMode = .scaleAspectFit
        portrait.backgroundColor = Stationery.paper
        portrait.layer.borderWidth = 1
        portrait.layer.borderColor = Art.gold.cgColor
        portrait.layer.masksToBounds = true
        name.numberOfLines = 0
        name.textColor = Stationery.paper
        role.numberOfLines = 0
        role.textAlignment = .center
        role.layer.masksToBounds = true
        role.layer.cornerRadius = 6
        role.backgroundColor = Art.gold
        role.textColor = Stationery.ink
        cue.numberOfLines = 0
        cue.textColor = Stationery.teal
        sheet.contentInsetAdjustmentBehavior = .never
        sheet.showsHorizontalScrollIndicator = false
        sheet.indicatorStyle = .black
        sheet.addSubview(cue)
        for item in [portrait, name, role, sheet] { addSubview(item) }
        NotificationCenter.default.addObserver(
            self, selector: #selector(resizeType(_:)), name: UIContentSizeCategory.didChangeNotification,
            object: nil)
    }
    required init?(coder: NSCoder) { nil }

    func place(in window: PlayWindow) {
        guard lane != window.left else { return }
        lane = window.left
        reflow()
    }

    func update(_ next: RuleReadout, reduced: Bool) {
        if let old = reading, old.selected == next.selected, old.lines == next.lines, old.name == next.name,
            old.cue == next.cue, old.role == next.role
        {
            return
        }
        let changed = reading?.selected != next.selected || reading?.name != next.name
        if changed {
            expanded = false
            sheet.contentOffset = .zero
            portrait.image = next.selected.map { RuleArt.portrait($0) }
        }
        name.text = next.name
        role.text = next.role
        cue.text = next.cue
        narration.accessibilityLabel = next.spoken
        while rows.count > next.lines.count { rows.removeLast().removeFromSuperview() }
        while rows.count < next.lines.count {
            let row = WishRow()
            sheet.addSubview(row)
            rows.append(row)
        }
        for (row, line) in zip(rows, next.lines) {
            row.configure(line, animated: !changed && !reduced)
        }
        reading = next
        reflow()
    }

    @objc private func toggleCopy() {
        expanded.toggle()
        reflow()
    }

    // Keep an unhandled tap on the paper from reaching SKView as an empty-seat tap.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {}

    @objc private func resizeType(_ change: Notification) { reflow() }

    private func reflow() {
        guard let reading, lane.width > 0, lane.height > 0 else { return }
        let w = min(150, lane.width)
        reveal.isEnabled = w < 100 || lane.height < 145
        let compact = reveal.isEnabled && !expanded
        let regular = UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traitCollection)
        let size = min(15, max(13, regular.pointSize))
        let available = w - 12
        let face: CGFloat = w >= 120 ? 34 : 28
        let today = reading.selected == nil
        name.font = Stationery.font(size + (w >= 120 ? 2 : 0), .heavy)
        role.font = Stationery.font(size, .semibold)
        let gap: CGFloat = 4
        let remaining = available - face - gap
        let stackFace = !today && name.intrinsicContentSize.width > remaining
        let titleX: CGFloat = today || stackFace ? 6 : face + gap + 6
        let titleW = max(1, w - titleX - 6)
        let limit = CGSize(width: titleW, height: 200)
        let nameH = ceil(name.sizeThatFits(limit).height)
        let chip = role.sizeThatFits(CGSize(width: max(1, titleW - 4), height: 120))
        role.isHidden = today || compact || reading.role.isEmpty
        let chipH = role.isHidden ? 0 : ceil(chip.height) + 2
        let textH = nameH + (chipH > 0 ? chipH + 2 : 0)
        let headH = max(textH, today || stackFace ? 24 : face)
        let start: CGFloat = 14 + (stackFace ? face + 1 : 0)
        let nameY = start + (headH - textH) / 2
        name.frame = CGRect(x: titleX, y: nameY, width: titleW, height: nameH)
        name.textAlignment = today || stackFace ? .center : .left
        let chipW = min(titleW, ceil(chip.width) + 8)
        role.frame = CGRect(
            x: stackFace ? (w - chipW) / 2 : titleX, y: name.frame.maxY + 2, width: chipW, height: chipH)
        portrait.isHidden = today
        portrait.frame = CGRect(
            x: stackFace ? (w - face) / 2 : 6, y: stackFace ? 13 : start + (headH - face) / 2,
            width: face, height: face)
        portrait.layer.cornerRadius = face / 2
        headerEnd = start + headH + 5
        let body = max(1, w - 10)
        cue.isHidden = compact || reading.cue == nil
        cue.font = .italicSystemFont(ofSize: size)
        let cueH = ceil(cue.sizeThatFits(CGSize(width: max(1, body - 8), height: 400)).height)
        cue.frame = CGRect(x: 4, y: 4, width: body - 8, height: cueH)
        var length = cue.isHidden ? 0 : cueH + 6
        var visible = length
        for (i, row) in rows.enumerated() {
            length += row.arrange(y: length, width: body, size: size, compact: compact)
            if i < 5 { visible = length }
        }
        let h = min(lane.height, headerEnd + visible + 11)
        frame = CGRect(x: lane.minX, y: lane.maxY - h, width: w, height: h)
        sheet.frame = CGRect(x: 5, y: headerEnd, width: body, height: max(0, h - headerEnd - 10))
        sheet.contentSize = CGSize(width: body, height: length)
        sheet.isScrollEnabled = length > sheet.bounds.height
        narration.accessibilityFrameInContainerSpace = bounds
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let g = UIGraphicsGetCurrentContext(), bounds.height > 24 else { return }
        let w = bounds.width
        let bottom = bounds.height - 5
        let page = UIBezierPath()
        page.move(to: CGPoint(x: 2, y: 15))
        page.addQuadCurve(to: CGPoint(x: 10, y: 7), controlPoint: CGPoint(x: 2, y: 7))
        page.addLine(to: CGPoint(x: w - 10, y: 7))
        page.addQuadCurve(to: CGPoint(x: w - 2, y: 15), controlPoint: CGPoint(x: w - 2, y: 7))
        page.addLine(to: CGPoint(x: w - 2, y: bottom))
        for i in 1...24 {
            let d = CGFloat((i * 13) % 7) / 3
            page.addLine(to: CGPoint(x: w - 2 - CGFloat(i) * (w - 4) / 24, y: bottom - d))
        }
        page.close()
        Stationery.parchment(page, in: bounds, context: g)
        g.saveGState()
        page.addClip()
        g.setFillColor(Stationery.teal.cgColor)
        g.fill(CGRect(x: 0, y: 0, width: w, height: headerEnd))
        g.setFillColor(UIColor.white.withAlphaComponent(0.09).cgColor)
        g.fill(CGRect(x: 0, y: 8, width: w, height: 3))
        g.setFillColor(Art.gold.cgColor)
        g.fill(CGRect(x: 0, y: headerEnd - 1, width: w, height: 1.5))
        g.restoreGState()
        let pin = CGRect(x: bounds.midX - 5.5, y: 1, width: 11, height: 11)
        Stationery.fill(
            UIBezierPath(ovalIn: pin.offsetBy(dx: 0, dy: 2)), Stationery.ink.withAlphaComponent(0.48))
        Stationery.fill(UIBezierPath(ovalIn: pin), Art.coral, rim: Stationery.red)
        let glint = CGRect(x: pin.minX + 2, y: pin.minY + 2, width: 4, height: 3)
        Stationery.fill(UIBezierPath(ovalIn: glint), Art.ivory)
    }
}
