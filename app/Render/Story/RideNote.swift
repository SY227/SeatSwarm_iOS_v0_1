import UIKit
import os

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
        if check.line?.glyph != line.glyph { icon.image = RuleArt.preparedIcon(line.glyph) }
        let changed = check.line?.status != line.status
        check.line = line
        copy.textColor = Stationery.ink
        copy.text = line.displayText
        accessibilityLabel = line.spoken
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        if animated && changed { Stationery.squash(check, beat: 0.08, follow: line.status == .satisfied) }
    }

    func showLoss(_ on: Bool) {
        guard !on || check.line?.status == .violated else { return }
        copy.textColor = on ? Stationery.red : Stationery.ink
    }

    /// Large text gets the full column under the shape and portrait.
    func arrange(y: CGFloat, width: CGFloat, size: CGFloat) -> CGFloat {
        copy.font = Stationery.font(size, .medium)
        let stacked = size >= 19 || width < 80
        let paired = width >= 119
        let left: CGFloat = stacked ? 3 : (paired ? 42 : 26)
        let room = max(1, width - left - 2)
        let lines = ceil(copy.sizeThatFits(CGSize(width: room, height: 6000)).height)
        let h = stacked ? lines + 35 : max(lines + 7, paired ? 31 : 40)
        frame = CGRect(x: 0, y: y, width: width, height: h)
        copy.frame = CGRect(x: left, y: stacked ? 28 : (h - lines) / 2, width: room, height: lines)
        if paired || stacked {
            let cy: CGFloat = stacked ? 15 : h / 2
            check.frame = CGRect(x: 2, y: cy - 8, width: 16, height: 16)
            icon.frame = CGRect(x: 20, y: cy - 10, width: 20, height: 20)
        } else {
            icon.frame = CGRect(x: 1, y: h / 2 - 18, width: 21, height: 21)
            check.frame = CGRect(x: 8, y: h / 2, width: 16, height: 16)
        }
        rule.frame = CGRect(x: 4, y: h - 0.5, width: width - 8, height: 0.5)
        return h
    }
}

/// A button is the unit of interaction and speech. The artwork and labels
/// never become extra VoiceOver stops or intercept a drag to scroll.
private final class PeekButton: UIButton {
    private let face = UIImageView()
    private let happyStatus = UIImageView()
    private let otherStatus = UIImageView()
    private let happyWish = UIImageView()
    private let otherWish = UIImageView()
    private let rider = UILabel()
    private let happyRequest = UILabel()
    private let otherRequest = UILabel()
    private let rule = UIView()
    private static let chair = UIImage(systemName: "chair.fill")
    private static let circle = UIImage(systemName: "circle")
    private static let check = UIImage(systemName: "checkmark")
    private var current: PeekRow?
    private var lastGlyph: RuleGlyph?
    private var request: UILabel { current?.status == .happy ? happyRequest : otherRequest }
    private var measuredWidth: CGFloat = 0
    private var top: CGFloat = 0
    private var happyHeight: CGFloat = 0
    private var otherHeight: CGFloat = 0
    private var contentHeight: CGFloat = 0
    private var padding: CGFloat = 0
    var open: ((Species) -> Void)?
    var needsMeasurement: Bool { contentHeight == 0 }
    var nameSize: CGFloat { rider.font.pointSize }
    var minimumFont: CGFloat { min(rider.font.pointSize, request.font.pointSize) }

    init() {
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityHint = "Shows this rider’s wishes."
        let icons: [UIView] = [face, happyStatus, otherStatus, happyWish, otherWish]
        for icon in icons { icon.contentMode = .scaleAspectFit }
        for label in [rider, happyRequest, otherRequest] {
            label.numberOfLines = 0
            label.textColor = Stationery.ink
        }
        // Keep both presentations bound. A change of scenery can switch
        // a rider back and forth without resolving or retinting symbols.
        happyStatus.image = Self.chair
        otherStatus.image = Self.circle
        happyWish.image = Self.check
        otherWish.image = Self.check
        happyStatus.tintColor = Stationery.pine
        otherStatus.tintColor = Stationery.red
        happyWish.tintColor = Stationery.pine
        otherWish.tintColor = Stationery.pine
        happyRequest.textColor = Stationery.pine
        happyRequest.text = "Happy"
        rule.backgroundColor = Stationery.toast.withAlphaComponent(0.24)
        let items: [UIView] = icons + [rider, happyRequest, otherRequest, rule]
        for item in items {
            item.isAccessibilityElement = false
            item.isUserInteractionEnabled = false
            addSubview(item)
        }
        addAction(
            UIAction { [weak self] _ in
                guard let self, let row = self.current else { return }
                self.open?(row.rider)
            }, for: .touchUpInside)
    }
    required init?(coder: NSCoder) { nil }

    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? Art.gold.withAlphaComponent(0.35) : .clear }
    }

    func update(_ row: PeekRow) {
        guard current != row else { return }
        let old = current
        current = row
        accessibilityLabel = row.spoken
        if old?.rider != row.rider {
            accessibilityIdentifier = "ride.peek." + row.rider.riderName
            rider.text = row.rider.riderName
            face.image = RuleArt.preparedPortrait(row.rider)
            measuredWidth = 0
            contentHeight = 0
        }
        let happy = row.status == .happy
        if old?.status != row.status {
            happyStatus.isHidden = !happy
            otherStatus.isHidden = happy
            happyWish.isHidden = !happy
            otherWish.isHidden = happy
            happyRequest.isHidden = !happy
            otherRequest.isHidden = happy
            contentHeight = 0
        }
        guard !happy else { return }
        if lastGlyph != row.glyph {
            lastGlyph = row.glyph
            otherWish.image = row.glyph.map { RuleArt.preparedIcon($0) } ?? Self.check
        }
        if otherRequest.text != row.text {
            otherRequest.text = row.text
            otherHeight = 0
            contentHeight = 0
        }
    }

    /// Each button belongs to a single rider. Reordering or a new spoken
    /// direction cannot affect its typesetting.
    func measure(width: CGFloat, nameFont: UIFont, wishFont: UIFont) -> CGFloat {
        let resized = measuredWidth != width || rider.font !== nameFont || request.font !== wishFont
        if !resized && contentHeight > 0 { return contentHeight }
        let small = width < 100
        let faceSide: CGFloat = small ? 17 : 21
        let icon: CGFloat = small ? 13 : 16
        if resized {
            measuredWidth = width
            padding = 0
            let size = nameFont.pointSize
            rider.font = nameFont
            rider.numberOfLines = size <= 13 ? 1 : 0
            rider.adjustsFontSizeToFitWidth = size <= 13
            rider.minimumScaleFactor = min(1, 11 / size)
            happyRequest.font = wishFont
            otherRequest.font = wishFont
            let start = faceSide + 2
            let end = width - icon - 1
            let nameW = max(1, end - start - 1)
            let nameH = ceil(rider.sizeThatFits(CGSize(width: nameW, height: 6000)).height)
            top = max(nameH, faceSide)
            face.frame = CGRect(x: 0, y: (top - faceSide) / 2, width: faceSide, height: faceSide)
            rider.frame = CGRect(x: start, y: (top - nameH) / 2, width: nameW, height: nameH)
            happyStatus.frame = CGRect(x: end, y: (top - icon) / 2, width: icon, height: icon)
            otherStatus.frame = happyStatus.frame
            happyHeight = 0
            otherHeight = 0
        }
        func place(_ label: UILabel, beside wish: UIImageView) -> CGFloat {
            let textW = max(1, width - icon - 4)
            let textH = ceil(label.sizeThatFits(CGSize(width: textW, height: 6000)).height)
            let lower = max(icon, textH)
            let left = (faceSide - icon) / 2
            let y = top + padding
            wish.frame = CGRect(x: left, y: y + (lower - icon) / 2, width: icon, height: icon)
            label.frame = CGRect(x: icon + 4, y: y + (lower - textH) / 2, width: textW, height: textH)
            return top + lower
        }
        if happyHeight == 0 { happyHeight = place(happyRequest, beside: happyWish) }
        if otherHeight == 0 && otherRequest.text != nil {
            otherHeight = place(otherRequest, beside: otherWish)
        }
        contentHeight = current?.status == .happy ? happyHeight : otherHeight
        return contentHeight
    }

    func arrange(at y: CGFloat, width: CGFloat, height: CGFloat) {
        let box = CGRect(x: 0, y: y, width: width, height: height)
        if bounds.size != box.size {
            rule.frame = CGRect(x: 2, y: height - 0.5, width: width - 4, height: 0.5)
        }
        if frame != box { frame = box }
        let pad = max(0, floor((height - contentHeight) / 2))
        if pad != padding {
            let topItems: [UIView] = [face, rider, happyStatus, otherStatus]
            let wishes: [UIView] = [happyWish, otherWish, happyRequest, otherRequest]
            for item in topItems + wishes { item.frame.origin.y += pad - padding }
            padding = pad
        }
    }

    var readable: Bool {
        guard minimumFont >= 11, let row = current, accessibilityLabel == row.spoken else { return false }
        return [rider, request].allSatisfy { label in
            let limit = CGSize(width: label.bounds.width, height: 6000)
            return bounds.contains(label.frame)
                && label.sizeThatFits(limit).height <= label.bounds.height + 0.5
        }
    }
}

final class RideNote: UIView {
    private var peek = PeekList()
    private var narrow = false
    private var listedStage: UInt64?
    private let peekLog = OSLog(subsystem: "ai.foxforgestudio.seats", category: .pointsOfInterest)
    private let peekTitle = UILabel()
    private let peekInstruction = UILabel()
    private var cells: [Species: PeekButton] = [:]
    private var peekFonts: (name: UIFont, wish: UIFont, narrow: Bool)?
    private var toolStyle: [ObjectIdentifier: Int] = [:]
    private var toolCache: [ObjectIdentifier: [Int: UIButton.Configuration]] = [:]
    private var visibleCells = [PeekButton]()
    var onRider: ((Species) -> Void)?
    let peekScroll = UIScrollView()
    var peekRows: [PeekRow] { peek.rows }
    var peekButtons: [UIButton] { visibleCells }
    var peekFontSize: CGFloat { visibleCells.map { $0.minimumFont }.min() ?? 0 }

    var onHint: (() -> Void)?
    var onUndo: (() -> Void)?
    let hintButton = UIButton(type: .system)
    let undoButton = UIButton(type: .system)
    private var reading: RuleReadout?
    private var preparedDetails: UInt64?
    private var preparedWidth: CGFloat = 0
    private var preparedCategory: UIContentSizeCategory?

    // The list and detail sheet use different labels, fonts and measurement paths.
    // Bind the real rows before the first tap, without sending game input or events.
    func prepareDetails(_ room: State) {
        let category = traitCollection.preferredContentSizeCategory
        guard lane.width > 0, lane.height > 0 else { return }
        if preparedDetails == room.stage.fingerprint && preparedWidth == lane.width
            && preparedCategory == category
        {
            return
        }
        let span = ClarityTiming.begin("Entry details")
        defer { span.end() }
        let original = RuleReadout(room)
        let offset = sheet.contentOffset
        UIView.performWithoutAnimation {
            // The first completed swap reveals Undo. Prepare both control
            // arrangements before then without changing button visibility.
            let initial = [undoButton, hintButton].filter { !$0.isHidden }
            let tablet = traitCollection.userInterfaceIdiom == .pad && lane.width >= 150
            let w = min(lane.width, tablet ? 204 : 150) - 10
            let paired = [undoButton, hintButton]
            let size = UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traitCollection)
            let pointSize = max(tablet ? 16 : 13, size.pointSize)
            for button in paired {
                tools([button], width: w, y: 0, size: pointSize)
                button.layoutIfNeeded()
            }
            tools(paired, width: w, y: 0, size: pointSize)
            for button in paired { button.layoutIfNeeded() }
            tools(initial, width: w, y: 0, size: pointSize)
            for rider in room.stage.cast {
                update(RuleReadout(room, selected: rider), reduced: true, room: room)
                sheet.layoutIfNeeded()
            }
            update(original, reduced: true, room: room)
            sheet.contentOffset = offset
        }
        preparedDetails = room.stage.fingerprint
        preparedWidth = lane.width
        preparedCategory = category
    }

    private var lane = CGRect.zero
    private let header = UIView()
    private let portrait = UIImageView()
    private let name = UILabel()
    private let role = UILabel()
    private let sheet = UIScrollView()
    private let verb = UILabel()
    private let cue = UILabel()
    private var rows: [WishRow] = []
    private lazy var narration = UIAccessibilityElement(accessibilityContainer: self)
    private var auditCategory: UIContentSizeCategory?
    var verbVisible: Bool {
        let label = sheet.isHidden ? peekInstruction : verb
        return !label.isHidden && !(label.text ?? "").isEmpty
    }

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
        header.backgroundColor = Stationery.teal
        header.layer.cornerRadius = 5
        portrait.contentMode = .scaleAspectFit
        portrait.backgroundColor = Stationery.paper
        portrait.layer.borderWidth = 1
        portrait.layer.borderColor = Art.gold.cgColor
        portrait.layer.masksToBounds = true
        name.textColor = Stationery.paper
        role.textAlignment = .center
        role.layer.masksToBounds = true
        role.layer.cornerRadius = 5
        role.backgroundColor = Art.gold
        role.textColor = Stationery.ink
        verb.textColor = Stationery.teal
        verb.textAlignment = .center
        verb.accessibilityIdentifier = "ride.verb"
        cue.textColor = Stationery.teal
        for text in [name, role, cue, verb] { text.numberOfLines = 0 }
        sheet.contentInsetAdjustmentBehavior = .never
        sheet.showsHorizontalScrollIndicator = false
        sheet.indicatorStyle = .black
        for item in [header, portrait, name, role, verb, cue] { sheet.addSubview(item) }
        addSubview(sheet)
        peekTitle.text = "Make everyone happy"
        peekTitle.numberOfLines = 2
        peekTitle.textAlignment = .center
        peekTitle.textColor = Stationery.paper
        peekTitle.backgroundColor = Stationery.teal
        peekTitle.layer.cornerRadius = 5
        peekTitle.clipsToBounds = true
        peekInstruction.textColor = Stationery.teal
        peekInstruction.numberOfLines = 0
        peekInstruction.textAlignment = .center
        peekScroll.contentInsetAdjustmentBehavior = .never
        peekScroll.showsHorizontalScrollIndicator = false
        peekScroll.indicatorStyle = .black
        peekScroll.clipsToBounds = true
        peekScroll.isAccessibilityElement = false
        peekScroll.accessibilityContainerType = .list
        for item in [peekTitle, peekInstruction, peekScroll] {
            item.isHidden = true
            addSubview(item)
        }
        prepare(hintButton, label: "Hint", symbol: "lightbulb.fill", id: "ride.hint")
        prepare(undoButton, label: "Undo", symbol: "arrow.uturn.backward", id: "ride.undo")
        hintButton.accessibilityHint = "Show the next clue."
        undoButton.accessibilityHint = "Restore the previous seating."
        hintButton.addAction(UIAction { [weak self] _ in self?.onHint?() }, for: .touchUpInside)
        undoButton.addAction(UIAction { [weak self] _ in self?.onUndo?() }, for: .touchUpInside)
    }
    required init?(coder: NSCoder) { nil }

    private func prepare(_ button: UIButton, label: String, symbol: String, id: String) {
        button.accessibilityIdentifier = id
        button.accessibilityLabel = label
        button.accessibilityTraits = .button
        button.isAccessibilityElement = true
        button.isHidden = true
        button.showsLargeContentViewer = true
        button.largeContentTitle = label
        button.largeContentImage = UIImage(systemName: symbol)
        button.addInteraction(UILargeContentViewerInteraction())
        addSubview(button)
    }

    private var highlight = 0
    func showWorse() {
        highlight += 1
        let key = highlight
        rows.forEach { $0.showLoss(true) }
        if !UIAccessibility.isReduceMotionEnabled {
            Stationery.squash(undoButton, beat: 0.12, follow: true)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.highlight == key else { return }
            self.rows.forEach { $0.showLoss(false) }
        }
    }

    private var toolsChanged = false

    func setTools(hints: Bool, canUndo: Bool) {
        guard hintButton.isHidden == hints || undoButton.isHidden == canUndo else { return }
        hintButton.isHidden = !hints
        undoButton.isHidden = !canUndo
        // The controller supplies the current reading immediately after this.
        // Never remeasure the old text and then repeat it for the new rows.
        toolsChanged = true
    }

    func place(in window: PlayWindow) {
        guard lane != window.left else { return }
        narrow = window.left.minY >= window.frame.maxY
        lane = window.left
        reflow()
    }

    private func refreshPeek(_ next: RuleReadout, room: State, dragging: Bool) {
        let span = ClarityTiming.begin("list")
        defer { span.end() }
        let newRoom = listedStage != room.stage.fingerprint
        let changed = peek.refresh(
            room, reading: next,
            dragging: dragging || peekScroll.isDragging || peekScroll.isDecelerating || peekScroll.isTracking)
        guard
            changed || reading?.selected != nil || reading?.instruction != next.instruction
                || reading?.cue != next.cue || sheet.isHidden == false
        else { return }
        os_signpost(.begin, log: peekLog, name: "Peek list")
        defer { os_signpost(.end, log: peekLog, name: "Peek list") }
        if newRoom { peekScroll.contentOffset = .zero }
        listedStage = room.stage.fingerprint
        let opening = peekScroll.isHidden
        let lessonChanged = reading?.instruction != next.instruction
        if opening {
            sheet.isHidden = true
            peekScroll.isHidden = false
            peekTitle.isHidden = false
            narration.accessibilityTraits = [.header, .staticText]
            narration.accessibilityHint = "Scroll through the riders. Choose one to see all their wishes."
        }
        if opening || lessonChanged || newRoom || reading?.cue != next.cue {
            peekInstruction.isHidden = next.instruction == nil
            narration.accessibilityLabel =
                "Make everyone happy. " + next.name + ". " + (next.instruction ?? "") + " " + (next.cue ?? "")
        }
        reading = next
        var needsLayout = opening || lessonChanged
        if changed {
            let binding = ClarityTiming.begin("Peek binding")
            let ordered = peek.rows.map { row in
                let cell: PeekButton
                if let previous = cells[row.rider] {
                    cell = previous
                } else {
                    cell = PeekButton()
                    cell.open = { [weak self] who in self?.onRider?(who) }
                    peekScroll.addSubview(cell)
                    cells[row.rider] = cell
                }
                if cell.isHidden { cell.isHidden = false }
                cell.update(row)
                if cell.needsMeasurement { needsLayout = true }
                return cell
            }
            binding.end()
            let order = ClarityTiming.begin("Peek order")
            if !visibleCells.elementsEqual(ordered, by: { $0 === $1 }) {
                for old in visibleCells where !ordered.contains(where: { $0 === old }) {
                    old.isHidden = true
                }
                visibleCells = ordered
                needsLayout = true
                peekScroll.accessibilityElements = ordered.map { $0 as Any }
            }
            order.end()
        }
        if needsLayout { reflow() }
    }

    private func arrangePeek(_ reading: RuleReadout, width: CGFloat, size: CGFloat) {
        let body = width - 10
        let buttons = [undoButton, hintButton].filter { !$0.isHidden }
        let lesson = reading.instruction != nil
        let foot: CGFloat = buttons.isEmpty && !lesson ? 0 : 46
        let small = body < 100
        if peekFonts?.name.pointSize != size || peekFonts?.narrow != small {
            peekFonts = (
                Stationery.font(size, .bold), Stationery.font(max(11, size - (small ? 2 : 1)), .medium),
                small
            )
            peekTitle.font = Stationery.font(small ? 11 : 12, .bold)
        }
        guard let fonts = peekFonts else { return }
        let headerHeight: CGFloat = 32
        var row: CGFloat = 44
        for cell in visibleCells {
            row = max(row, cell.measure(width: body, nameFont: fonts.name, wishFont: fonts.wish))
        }
        let count: CGFloat = narrow ? 2.5 : 3.5
        let reserve = 17 + headerHeight + foot
        let viewport = max(1, min(lane.height - reserve, row * count))
        let height = min(lane.height, reserve + viewport)
        let paper = CGRect(x: lane.minX, y: lane.maxY - height, width: width, height: height)
        let heading = CGRect(x: 5, y: 9, width: body, height: headerHeight)
        let list = CGRect(x: 5, y: 9 + headerHeight, width: body, height: viewport)
        if frame != paper { frame = paper }
        if peekTitle.frame != heading { peekTitle.frame = heading }
        if peekScroll.frame != list { peekScroll.frame = list }
        for (index, cell) in visibleCells.enumerated() {
            cell.arrange(at: CGFloat(index) * row, width: body, height: row)
        }
        let length = CGFloat(visibleCells.count) * row
        let extent = CGSize(width: body, height: length)
        if peekScroll.contentSize != extent { peekScroll.contentSize = extent }
        if peekScroll.isScrollEnabled != (length > viewport) {
            peekScroll.isScrollEnabled = length > viewport
        }
        if !peekScroll.isDragging && !peekScroll.isDecelerating {
            let offset = max(0, min(peekScroll.contentOffset.y, length - viewport))
            if offset != peekScroll.contentOffset.y { peekScroll.contentOffset.y = offset }
        }
        let y = peekScroll.frame.maxY + 2
        if lesson {
            // Keep the lesson in view even when scrolling through the cast.
            let rail: CGFloat = buttons.isEmpty ? 0 : 45
            tools(buttons, width: rail, y: y, size: 16)
            let available = body - rail
            peekInstruction.frame = CGRect(x: 5 + rail, y: y, width: available, height: 44)
            peekInstruction.font = Stationery.font(11, .semibold)
            peekInstruction.text = reading.instruction
            let limit = CGSize(width: available, height: 6000)
            if peekInstruction.sizeThatFits(limit).height > 44 {
                peekInstruction.text = available >= 68 ? "Drag Duckling beside Mum" : "Drag Duckling by Mum"
            }
        } else {
            tools(buttons, width: body, y: y, size: size)
        }
        narration.accessibilityFrameInContainerSpace = peekTitle.frame
        accessibilityElements = [narration as Any, peekScroll as Any] + buttons.map { $0 as Any }
    }

    func update(_ next: RuleReadout, reduced: Bool, room: State, dragging: Bool = false) {
        defer {
            if toolsChanged { reflow() }
        }
        if next.selected == nil {
            refreshPeek(next, room: room, dragging: dragging)
            return
        }
        if !peekScroll.isHidden {
            peekScroll.isHidden = true
            peekTitle.isHidden = true
            peekInstruction.isHidden = true
            sheet.isHidden = false
            narration.accessibilityTraits = .staticText
            narration.accessibilityHint = nil
        }
        if let old = reading, old.selected == next.selected, old.lines == next.lines, old.name == next.name,
            old.cue == next.cue, old.role == next.role, old.instruction == next.instruction
        {
            return
        }
        let changed = reading?.selected != next.selected || reading?.name != next.name
        if changed {
            sheet.contentOffset = .zero
            portrait.image = next.selected.map { RuleArt.preparedPortrait($0) }
        }
        name.text = next.name
        role.text = next.role
        cue.text = next.cue
        verb.text = next.instruction
        narration.accessibilityLabel = (next.instruction.map { $0 + ". " } ?? "") + next.spoken
        while rows.count > next.lines.count { rows.removeLast().removeFromSuperview() }
        while rows.count < next.lines.count {
            let row = WishRow()
            sheet.addSubview(row)
            rows.append(row)
        }
        for (row, line) in zip(rows, next.lines) {
            row.configure(line, animated: !changed && !reduced)
        }
        let needsLayout =
            changed || reading?.cue != next.cue || reading?.role != next.role
            || reading?.instruction != next.instruction
            || reading?.lines.map(\.displayText) != next.lines.map(\.displayText)
        reading = next
        if needsLayout { reflow() }
    }

    // Unhandled paper touches never reach SpriteKit as empty-seat taps.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {}
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {}

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.preferredContentSizeCategory
            != traitCollection.preferredContentSizeCategory
        {
            reflow()
        }
    }

    #if DEBUG
        func qaTextSize(_ category: UIContentSizeCategory?) {
            auditCategory = category
            reflow()
        }

        /// Inspect content coordinates even for lines initially below the fold.
        var qaReadablePointSize: CGFloat? {
            if !peekScroll.isHidden {
                let page = CGRect(origin: .zero, size: peekScroll.contentSize)
                guard bounds.contains(peekScroll.frame),
                    peekScroll.isScrollEnabled || page.height <= peekScroll.bounds.height,
                    visibleCells.allSatisfy({ $0.readable && page.contains($0.frame) })
                else { return nil }
                return visibleCells.first?.nameSize
            }
            let page = CGRect(origin: .zero, size: sheet.contentSize)
            let words = narration.accessibilityLabel ?? ""
            guard bounds.contains(sheet.frame), page.width <= sheet.bounds.width,
                sheet.isScrollEnabled || page.height <= sheet.bounds.height,
                rows.allSatisfy({ row in
                    guard let label = row.accessibilityLabel else { return false }
                    return !label.isEmpty && words.contains(label) && page.contains(row.frame)
                })
            else { return nil }
            func fits(_ item: UIView) -> Bool {
                if item.isHidden { return true }
                if let label = item as? UILabel, !(label.text ?? "").isEmpty {
                    let area = label.convert(label.bounds, to: sheet)
                    let needed = label.sizeThatFits(CGSize(width: area.width, height: 6000))
                    return page.contains(area) && needed.height <= area.height + 0.5
                }
                return item.subviews.allSatisfy(fits)
            }
            let text: [UIView] = [name, role, cue, verb]
            guard text.allSatisfy(fits), rows.allSatisfy({ fits($0) }) else { return nil }
            return verb.font.pointSize
        }
    #endif

    private func tools(_ buttons: [UIButton], width: CGFloat, y: CGFloat, size: CGFloat) {
        let span = width / CGFloat(max(1, buttons.count))
        for (index, button) in buttons.enumerated() {
            let box = CGRect(x: 5 + CGFloat(index) * span, y: y, width: span - 1, height: 44)
            if button.frame != box { button.frame = box }
            let id = ObjectIdentifier(button)
            let mode = size > 15 ? 0 : buttons.count
            guard toolStyle[id] != mode else { continue }
            toolStyle[id] = mode
            let timing = ClarityTiming.begin("Note controls")
            defer { timing.end() }
            if let prepared = toolCache[id]?[mode] {
                button.configuration = prepared
                continue
            }
            let ticket = button === undoButton
            var style = UIButton.Configuration.filled()
            style.baseForegroundColor = ticket ? Stationery.ink : .white
            style.baseBackgroundColor = ticket ? Art.gold : Stationery.teal
            style.cornerStyle = .medium
            style.image = button.largeContentImage
            style.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(
                pointSize: size > 15 ? 21 : 16, weight: .bold)
            if size <= 15 {
                var title = AttributedString(button.accessibilityLabel ?? "")
                title.font = Stationery.font(13, .bold)
                style.attributedTitle = title
                style.imagePlacement = buttons.count == 1 ? .leading : .top
                style.imagePadding = buttons.count == 1 ? 5 : 1
            }
            style.contentInsets = NSDirectionalEdgeInsets(top: 1, leading: 1, bottom: 1, trailing: 1)
            toolCache[id, default: [:]][mode] = style
            button.configuration = style
        }
    }

    /// The footer never scrolls. Even the title and role join the vertical
    /// scroll region so AX5 cannot squeeze the requests out of the column.
    private func reflow() {
        toolsChanged = false
        let span = ClarityTiming.begin("Note layout")
        defer { span.end() }
        guard let reading, lane.width > 0, lane.height > 0 else { return }
        let tablet = traitCollection.userInterfaceIdiom == .pad && lane.width >= 150
        let w = min(tablet ? 204 : 150, lane.width)
        let body = max(1, w - 10)
        let traits =
            auditCategory.map { UITraitCollection(preferredContentSizeCategory: $0) } ?? traitCollection
        let preferred = UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traits)
        let size = max(tablet ? 16 : 13, preferred.pointSize)
        if reading.selected == nil {
            arrangePeek(reading, width: w, size: size)
            return
        }
        let face: CGFloat = w >= 120 ? 34 : 28
        let today = reading.selected == nil
        name.font = Stationery.font(size + (w >= 120 ? 2 : 0), .heavy)
        role.font = Stationery.font(size, .semibold)
        let stackFace =
            !today
            && max(name.intrinsicContentSize.width, role.intrinsicContentSize.width + 4)
                > body - face - 9
        let titleX: CGFloat = today || stackFace ? 3 : face + 5
        let titleW = max(1, body - titleX - 3)
        let start: CGFloat = 4 + (stackFace ? face + 1 : 0)
        let limit = CGSize(width: titleW, height: 5000)
        let nameH = ceil(name.sizeThatFits(limit).height)
        role.isHidden = today || reading.role.isEmpty
        let chipH = role.isHidden ? 0 : ceil(role.sizeThatFits(limit).height) + 2
        let textH = nameH + (chipH > 0 ? chipH + 2 : 0)
        let headH = max(textH, today || stackFace ? 0 : face)
        let nameY = start + (headH - textH) / 2
        name.frame = CGRect(x: titleX, y: nameY, width: titleW, height: nameH)
        name.textAlignment = today || stackFace ? .center : .left
        role.frame = CGRect(x: titleX, y: name.frame.maxY + 2, width: titleW, height: chipH)
        portrait.isHidden = today
        portrait.frame = CGRect(
            x: stackFace ? (body - face) / 2 : 2, y: stackFace ? 3 : start + (headH - face) / 2,
            width: face, height: face)
        portrait.layer.cornerRadius = face / 2
        var length = start + headH + 4
        header.frame = CGRect(x: 0, y: 0, width: body, height: length)
        verb.isHidden = reading.instruction == nil
        verb.font = Stationery.font(size, .bold)
        cue.isHidden = reading.cue == nil
        cue.font = .italicSystemFont(ofSize: size)
        for item in [verb, cue] where !item.isHidden {
            let width = max(1, body - 4)
            let height = ceil(item.sizeThatFits(CGSize(width: width, height: 6000)).height)
            item.frame = CGRect(x: 2, y: length + 3, width: width, height: height)
            length += height + 4
        }
        for row in rows { length += row.arrange(y: length, width: body, size: size) }
        let buttons = [undoButton, hintButton].filter { !$0.isHidden }
        let footer: CGFloat = buttons.isEmpty ? 0 : 47
        let h = min(lane.height, length + footer + 19)
        frame = CGRect(x: lane.minX, y: lane.maxY - h, width: w, height: h)
        sheet.frame = CGRect(x: 5, y: 10, width: body, height: max(1, h - footer - 19))
        sheet.contentSize = CGSize(width: body, height: length)
        sheet.isScrollEnabled = length > sheet.bounds.height
        tools(buttons, width: body, y: sheet.frame.maxY + 3, size: size)
        narration.accessibilityFrameInContainerSpace = sheet.frame
        accessibilityElements = [narration as Any] + buttons.map { $0 as Any }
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
        let pin = CGRect(x: bounds.midX - 5.5, y: 1, width: 11, height: 11)
        Stationery.fill(
            UIBezierPath(ovalIn: pin.offsetBy(dx: 0, dy: 2)), Stationery.ink.withAlphaComponent(0.48))
        Stationery.fill(UIBezierPath(ovalIn: pin), Art.coral, rim: Stationery.red)
        let glint = CGRect(x: pin.minX + 2, y: pin.minY + 2, width: 4, height: 3)
        Stationery.fill(UIBezierPath(ovalIn: glint), Art.ivory)
    }
}
