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

    private struct FontKey: Hashable {
        let size, weight: CGFloat
    }
    private static var fonts = [FontKey: UIFont]()

    static func font(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let key = FontKey(size: size, weight: weight.rawValue)
        if let face = fonts[key] { return face }
        let face = UIFont.systemFont(ofSize: size, weight: weight)
        let rounded = UIFont(
            descriptor: face.fontDescriptor.withDesign(.rounded) ?? face.fontDescriptor, size: size)
        if fonts.count >= 96 { fonts.removeAll(keepingCapacity: true) }
        fonts[key] = rounded
        return rounded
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
        let span = ClarityTiming.begin("Wish mark")
        defer { span.end() }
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
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        rule.backgroundColor = Stationery.toast.withAlphaComponent(0.22)
        for item in [icon, check, copy, rule] { addSubview(item) }
    }
    required init?(coder: NSCoder) { nil }

    func configure(_ line: RuleLine, animated: Bool) {
        guard check.line != line else { return }
        if check.line?.glyph != line.glyph { icon.image = RuleArt.preparedIcon(line.glyph) }
        let changed = check.line?.status != line.status
        check.line = line
        showLoss(false)
        if copy.text != line.displayText { copy.text = line.displayText }
        let spoken = line.spoken
        if accessibilityLabel != spoken { accessibilityLabel = spoken }
        if animated && changed { Stationery.squash(check, beat: 0.08, follow: line.status == .satisfied) }
    }

    func prepareInk() {
        check.layer.displayIfNeeded()
        copy.layer.displayIfNeeded()
    }

    func showLoss(_ on: Bool) {
        guard !on || check.line?.status == .violated else { return }
        let tint = on ? Stationery.red : Stationery.ink
        if copy.textColor != tint { copy.textColor = tint }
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
    private var panel = Face()
    private var faces = [Face]()
    var current: PeekRow? { panel.current }
    override var accessibilityLabel: String? {
        get { current?.spoken ?? super.accessibilityLabel }
        set { super.accessibilityLabel = newValue }
    }
    var open: ((Species) -> Void)?
    var needsMeasurement: Bool { panel.needsMeasurement }
    var nameSize: CGFloat { panel.nameSize }
    var minimumFont: CGFloat { panel.minimumFont }
    var readable: Bool {
        guard let row = current, accessibilityLabel == row.spoken else { return false }
        return !panel.layer.isHidden && bounds.contains(panel.frame) && panel.readable
            && faces.allSatisfy { $0 === panel || $0.layer.isHidden }
    }

    init() {
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityHint = "Shows this rider’s wishes."
        addSubview(panel)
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
        if let target = faces.first(where: { $0.current == row }) {
            // Only the parent has touch and speech semantics. Reuse the
            // prepared layers without invalidating each UIKit subtree.
            let next = target.layer
            panel.layer.isHidden = true
            panel = target
            next.isHidden = false
            if UIAccessibility.isVoiceOverRunning { accessibilityLabel = row.spoken }
            return
        }
        if current?.rider != row.rider {
            accessibilityIdentifier = "ride.peek." + row.rider.riderName
        }
        discardFaces()
        panel.bind(row)
        accessibilityLabel = row.spoken
    }

    /// A passive group of live labels and symbols. Only the parent button
    /// participates in taps, scrolling and VoiceOver.
    private final class Face: UIView {
        func bind(_ row: PeekRow) {
            guard current != row else { return }
            let old = current
            current = row
            if old?.rider != row.rider {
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
            guard minimumFont >= 11 else { return false }
            return [rider, request].allSatisfy { label in
                let limit = CGSize(width: label.bounds.width, height: 6000)
                return bounds.contains(label.frame)
                    && label.sizeThatFits(limit).height <= label.bounds.height + 0.5
            }
        }

        var fonts: (UIFont, UIFont) { (rider.font, request.font) }

        func prepareInk() {
            layoutIfNeeded()
            rider.layer.displayIfNeeded()
            request.layer.displayIfNeeded()
        }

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
        private(set) var current: PeekRow?
        private var lastGlyph: RuleGlyph?
        private var request: UILabel { current?.status == .happy ? happyRequest : otherRequest }
        private var measuredWidth: CGFloat = 0
        private var top: CGFloat = 0
        private var happyHeight: CGFloat = 0
        private var otherHeight: CGFloat = 0
        private var contentHeight: CGFloat = 0
        private var padding: CGFloat = 0
        var needsMeasurement: Bool { contentHeight == 0 }
        var nameSize: CGFloat { rider.font.pointSize }
        var minimumFont: CGFloat { min(rider.font.pointSize, request.font.pointSize) }

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            accessibilityElementsHidden = true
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
        }
        required init?(coder: NSCoder) { nil }
    }

    func discardFaces() {
        for face in faces where face !== panel { face.removeFromSuperview() }
        faces.removeAll(keepingCapacity: true)
    }

    /// Only reuse rows that fit the current pitch. Taller text and unseated
    /// riders go through the ordinary measuring and scrolling path.
    func prepareFaces(_ options: [PeekRow]) {
        guard !Art.playing, let row = current, !bounds.isEmpty else { return }
        discardFaces()
        panel.prepareInk()
        faces = [panel]
        let (name, wish) = panel.fonts
        for option in options where option != row {
            let face = Face()
            face.bind(option)
            let height = face.measure(width: bounds.width, nameFont: name, wishFont: wish)
            guard height <= bounds.height else { continue }
            face.arrange(at: 0, width: bounds.width, height: bounds.height)
            addSubview(face)
            face.prepareInk()
            face.layer.isHidden = true
            faces.append(face)
        }
    }

    func measure(width: CGFloat, nameFont: UIFont, wishFont: UIFont) -> CGFloat {
        if width != bounds.width || panel.fonts.0 !== nameFont || panel.fonts.1 !== wishFont {
            discardFaces()
        }
        return panel.measure(width: width, nameFont: nameFont, wishFont: wishFont)
    }

    func arrange(at y: CGFloat, width: CGFloat, height: CGFloat) {
        let box = CGRect(x: 0, y: y, width: width, height: height)
        if bounds.size != box.size { discardFaces() }
        if frame != box { frame = box }
        panel.arrange(at: 0, width: width, height: height)
    }
}

/// One reusable scroll view per species. Each keeps its own label layout,
/// glyphs and marks. Only the active page is visible and included in speech.
private final class DetailSheet: UIScrollView {
    struct Layout: Equatable {
        let lane: CGRect
        let width, size: CGFloat
        let category: UIContentSizeCategory
        let hints, undo: Bool
    }

    let header = UIView()
    let portrait = UIImageView()
    let name = UILabel()
    let role = UILabel()
    let verb = UILabel()
    let cue = UILabel()
    var rows: [WishRow] = []
    var bound: RuleReadout?
    var layoutKey: Layout?
    var pageFrame = CGRect.zero

    // Layout sizes labels but leaves their first backing store deferred.
    // Prepare only the live text and marks, preserving scroll and VoiceOver.
    func prepareInk() {
        guard !Art.playing else { return }
        let span = ClarityTiming.begin("Entry detail ink")
        defer { span.end() }
        for label in [name, role, verb, cue] where !label.isHidden {
            label.layer.displayIfNeeded()
        }
        for row in rows { row.prepareInk() }
    }

    init() {
        super.init(frame: .zero)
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
        contentInsetAdjustmentBehavior = .never
        showsHorizontalScrollIndicator = false
        indicatorStyle = .black
        for item in [header, portrait, name, role, verb, cue] { addSubview(item) }
    }
    required init?(coder: NSCoder) { nil }
}

/// Only the stationary background uses this layer. UIKit continues to
/// display and hit-test every label, mark, button and scroll view.
private final class NoteSurface: CALayer {
    var page: (image: CGImage, size: CGSize, scale: CGFloat)?

    override func display() {
        guard let page, page.size == bounds.size, page.scale == contentsScale else {
            super.display()
            return
        }
        let span = ClarityTiming.begin("Note contents")
        defer { span.end() }
        contents = page.image
    }
}

final class RideNote: UIView {
    override class var layerClass: AnyClass { NoteSurface.self }

    private var peek = PeekList()
    // A pending reorder can outlive the last simulation change. Only check the
    // scroll view while a change is pending, including tracking without a drag.
    private var waitingForScroll = false
    private var scrolling: Bool {
        peekScroll.isTracking || peekScroll.isDragging || peekScroll.isDecelerating
    }
    var needsPeekRefresh: Bool { waitingForScroll && !scrolling }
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
    // UIKit rebuilds a configured button's content even when the supplied
    // configuration is cached. Keep one native button for each arrangement.
    private let singleHint = UIButton(type: .system)
    private let singleUndo = UIButton(type: .system)
    private let pairedHint = UIButton(type: .system)
    private let pairedUndo = UIButton(type: .system)
    private var usingPair = false
    private var peekBar: (width: CGFloat, y: CGFloat, size: CGFloat)?
    var hintButton: UIButton { usingPair ? pairedHint : singleHint }
    var undoButton: UIButton { usingPair ? pairedUndo : singleUndo }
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
            && preparedCategory == category && paperScale == contentScaleFactor
            && paperLaneHeight == lane.height
        {
            return
        }
        let span = ClarityTiming.begin("Entry details")
        defer { span.end() }
        paperPages.removeAll(keepingCapacity: true)
        bindPaper()
        paperPixels = 0
        paperScale = contentScaleFactor
        paperLaneHeight = lane.height
        preparePaper()
        let original = RuleReadout(room)
        let offset = sheet.contentOffset
        UIView.performWithoutAnimation {
            // The first completed swap reveals Undo. Prepare both control
            // arrangements before then without changing button visibility.
            let initial = [undoButton, hintButton].filter { !$0.isHidden }
            let tablet = traitCollection.userInterfaceIdiom == .pad && lane.width >= 150
            let w = min(lane.width, tablet ? 204 : 150) - 10
            let paired = [pairedUndo, pairedHint]
            let size = UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traitCollection)
            let pointSize = max(tablet ? 16 : 13, size.pointSize)
            for button in [singleUndo, singleHint] {
                tools([button], width: w, y: 0, size: pointSize)
                button.layoutIfNeeded()
            }
            tools(paired, width: w, y: 0, size: pointSize)
            for button in paired { button.layoutIfNeeded() }
            tools(initial, width: w, y: 0, size: pointSize)
            preparePaper()
            for rider in room.stage.cast {
                update(RuleReadout(room, selected: rider), reduced: true, room: room)
                sheet.layoutIfNeeded()
                sheet.prepareInk()
                preparePaper()
            }
            update(original, reduced: true, room: room)
            for (cell, row) in zip(visibleCells, peek.rows) {
                cell.prepareFaces(PeekRow.presentations(for: row.rider, in: room))
            }
            preparePaper()
            sheet.contentOffset = offset
        }
        preparedDetails = room.stage.fingerprint
        preparedWidth = lane.width
        preparedCategory = category
    }

    private var lane = CGRect.zero
    private var pages: [Species: DetailSheet] = [:]
    private var sheet = DetailSheet()
    private var header: UIView { sheet.header }
    private var portrait: UIImageView { sheet.portrait }
    private var name: UILabel { sheet.name }
    private var role: UILabel { sheet.role }
    private var verb: UILabel { sheet.verb }
    private var cue: UILabel { sheet.cue }
    private var rows: [WishRow] { sheet.rows }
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
        addSubview(sheet)
        peekTitle.text = "Make everyone happy"
        peekTitle.numberOfLines = 0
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
        for button in [singleHint, pairedHint] {
            prepare(button, label: "Hint", symbol: "lightbulb.fill", id: "ride.hint")
            button.accessibilityHint = "Show the next clue."
            button.addAction(UIAction { [weak self] _ in self?.onHint?() }, for: .touchUpInside)
        }
        for button in [singleUndo, pairedUndo] {
            prepare(button, label: "Undo", symbol: "arrow.uturn.backward", id: "ride.undo")
            button.accessibilityHint = "Restore the previous seating."
            button.addAction(UIAction { [weak self] _ in self?.onUndo?() }, for: .touchUpInside)
        }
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
        let marked = rows
        marked.forEach { $0.showLoss(true) }
        if !UIAccessibility.isReduceMotionEnabled {
            Stationery.squash(undoButton, beat: 0.12, follow: true)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self else { return }
            if self.highlight == key || marked.first !== self.rows.first {
                marked.forEach { $0.showLoss(false) }
            }
        }
    }

    private lazy var hintOrder: [Any] = [narration, peekScroll, singleHint]
    private var toolsChanged = false

    func setTools(hints: Bool, canUndo: Bool) {
        guard hintButton.isHidden == hints || undoButton.isHidden == canUndo else { return }
        let visibility = ClarityTiming.begin("Note footer visibility")
        let pair = hints && canUndo
        if usingPair != pair {
            if !hintButton.isHidden { hintButton.isHidden = true }
            if !undoButton.isHidden { undoButton.isHidden = true }
            usingPair = pair
        }
        if hintButton.isHidden == hints { hintButton.isHidden = !hints }
        if undoButton.isHidden == canUndo { undoButton.isHidden = !canUndo }
        visibility.end()
        // An occupied footer keeps exactly 46 points when Undo appears
        // or disappears. The rider list and its scroll offset stay put.
        if let bar = peekBar, hints || canUndo, !toolsChanged {
            if hints && !canUndo {
                // The paired layout already positioned the single Hint in this bar.
                let speech = ClarityTiming.begin("Note footer speech")
                accessibilityElements = hintOrder
                speech.end()
                return
            }
            let buttons = [undoButton, hintButton].filter { !$0.isHidden }
            tools(buttons, width: bar.width, y: bar.y, size: bar.size)
            accessibilityElements = [narration as Any, peekScroll as Any] + buttons.map { $0 as Any }
            return
        }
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
        waitingForScroll = !newRoom && scrolling
        let changed = peek.refresh(room, reading: next, dragging: dragging || waitingForScroll)
        guard
            changed || reading?.selected != nil || reading?.instruction != next.instruction
                || reading?.cue != next.cue || sheet.isHidden == false
        else { return }
        os_signpost(.begin, log: peekLog, name: "Peek list")
        defer { os_signpost(.end, log: peekLog, name: "Peek list") }
        if newRoom { peekScroll.contentOffset = .zero }
        listedStage = room.stage.fingerprint
        let opening = peekScroll.isHidden
        let praised = next.cue == GuidedRide.praise
        let lessonChanged =
            reading?.instruction != next.instruction || (reading?.cue == GuidedRide.praise) != praised
        if opening {
            sheet.isHidden = true
            peekScroll.isHidden = false
            peekTitle.isHidden = false
            narration.accessibilityTraits = [.header, .staticText]
            narration.accessibilityHint = "Scroll through the riders. Choose one to see all their wishes."
        }
        if opening || lessonChanged || newRoom || reading?.cue != next.cue {
            let hidden = next.instruction == nil
            if peekInstruction.isHidden != hidden { peekInstruction.isHidden = hidden }
            let title = praised ? GuidedRide.praise : "Make everyone happy"
            if peekTitle.text != title { peekTitle.text = title }
            let label =
                praised
                ? title
                : "Make everyone happy. " + next.name + ". " + (next.instruction ?? "") + " "
                    + (next.cue ?? "")
            if narration.accessibilityLabel != label { narration.accessibilityLabel = label }
        }
        reading = next
        var needsLayout = opening || lessonChanged
        if changed {
            let binding = ClarityTiming.begin("Peek binding")
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            let ordered = peek.rows.map { row in
                let cell: PeekButton
                if let previous = cells[row.rider] {
                    if !newRoom && previous.current == row { return previous }
                    cell = previous
                } else {
                    cell = PeekButton()
                    cell.open = { [weak self] who in self?.onRider?(who) }
                    peekScroll.addSubview(cell)
                    cells[row.rider] = cell
                }
                if cell.isHidden { cell.isHidden = false }
                if newRoom { cell.discardFaces() }
                cell.update(row)
                if cell.needsMeasurement { needsLayout = true }
                return cell
            }
            binding.end()
            let order = ClarityTiming.begin("Peek order")
            if !visibleCells.elementsEqual(ordered, by: { $0 === $1 }) {
                // A landmark changes wishes, but only a new room can remove riders.
                if newRoom {
                    for old in visibleCells where !ordered.contains(where: { $0 === old }) {
                        old.isHidden = true
                    }
                }
                if needsLayout || toolsChanged || newRoom || !moveRows(ordered) {
                    needsLayout = true
                }
                visibleCells = ordered
                peekScroll.accessibilityElements = ordered.map { $0 as Any }
            }
            CATransaction.commit()
            order.end()
        }
        if needsLayout { reflow() }
    }

    /// Reordering an unchanged set of equal-height buttons cannot alter
    /// the paper, the controls, the viewport or its current scroll offset.
    private func moveRows(_ ordered: [PeekButton]) -> Bool {
        guard let size = ordered.first?.bounds.size, size.height >= 44,
            ordered.count == visibleCells.count,
            ordered.dropFirst().allSatisfy({ $0.bounds.size == size })
        else { return false }
        // arrangePeek places every row at x = 0. Use the previous order
        // to identify displaced buttons without round-tripping UIKit frames.
        for (index, cell) in ordered.enumerated() where visibleCells[index] !== cell {
            cell.center = CGPoint(x: size.width / 2, y: CGFloat(index) * size.height + size.height / 2)
        }
        return true
    }

    private func arrangePeek(_ reading: RuleReadout, width: CGFloat, size: CGFloat) {
        let body = width - 10
        let buttons = [undoButton, hintButton].filter { !$0.isHidden }
        let lesson = reading.instruction != nil
        let foot: CGFloat = buttons.isEmpty && !lesson ? 0 : 46
        // Keep “View-side window” on one line at regular phone sizes.
        // Dynamic Type and tablet layouts retain their larger requested face.
        let small = body < 100 || (size <= 13 && body < 130)
        if peekFonts?.name.pointSize != size || peekFonts?.narrow != small {
            peekFonts = (
                Stationery.font(size, .bold), Stationery.font(max(11, size - (small ? 2 : 1)), .medium),
                small
            )
            peekTitle.font = Stationery.font(small ? 11 : 12, .bold)
        }
        guard let fonts = peekFonts else { return }
        let headerHeight: CGFloat =
            reading.cue == GuidedRide.praise
            ? max(32, ceil(peekTitle.sizeThatFits(CGSize(width: body, height: 120)).height) + 4) : 32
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
            peekInstruction.text = reading.instruction.map { $0 + "." }
            let limit = CGSize(width: available, height: 6000)
            if peekInstruction.sizeThatFits(limit).height > 44 {
                peekInstruction.text = available >= 68 ? "Drag Duckling beside Mum" : "Drag Duckling by Mum"
            }
        } else {
            tools(buttons, width: body, y: y, size: size)
            if !buttons.isEmpty {
                // Keep the full-width Hint ready when Undo expires. A change to
                // type size, lesson or sheet invalidates this bar in reflow().
                if hintButton !== singleHint || singleHint.isHidden {
                    tools([singleHint], width: body, y: y, size: size)
                    singleHint.layoutIfNeeded()
                }
                peekBar = (body, y, size)
            }
        }
        narration.accessibilityFrameInContainerSpace = peekTitle.frame
        if buttons.count == 1 && buttons.first === singleHint {
            accessibilityElements = hintOrder
        } else {
            accessibilityElements = [narration as Any, peekScroll as Any] + buttons.map { $0 as Any }
        }
    }

    func update(_ next: RuleReadout, reduced: Bool, room: State, dragging: Bool = false) {
        defer {
            if toolsChanged { reflow() }
        }
        if next.selected == nil {
            refreshPeek(next, room: room, dragging: dragging)
            return
        }
        waitingForScroll = false
        if !peekScroll.isHidden {
            peekScroll.isHidden = true
            peekTitle.isHidden = true
            peekInstruction.isHidden = true
            narration.accessibilityTraits = .staticText
            narration.accessibilityHint = nil
        }
        if let old = reading, old.selected == next.selected, old.lines == next.lines, old.name == next.name,
            old.cue == next.cue, old.role == next.role, old.instruction == next.instruction
        {
            return
        }
        guard let rider = next.selected else { return }
        let span = ClarityTiming.begin("Detail binding")
        defer { span.end() }
        let changed = reading?.selected != rider
        if changed {
            let page: DetailSheet
            if let prepared = pages[rider] {
                page = prepared
            } else {
                page = pages.isEmpty ? sheet : DetailSheet()
                pages[rider] = page
                page.portrait.image = RuleArt.preparedPortrait(rider)
                if page.superview == nil { insertSubview(page, at: 0) }
            }
            if sheet !== page {
                if !sheet.isHidden { sheet.isHidden = true }
                sheet = page
            }
            if sheet.isHidden { sheet.isHidden = false }
            if sheet.contentOffset != .zero { sheet.contentOffset = .zero }
        }
        let spoken = (next.instruction.map { $0 + ". " } ?? "") + next.spoken
        if narration.accessibilityLabel != spoken { narration.accessibilityLabel = spoken }
        if sheet.bound != next {
            if name.text != next.name { name.text = next.name }
            if role.text != next.role { role.text = next.role }
            if cue.text != next.cue { cue.text = next.cue }
            if verb.text != next.instruction { verb.text = next.instruction }
            while rows.count > next.lines.count { sheet.rows.removeLast().removeFromSuperview() }
            while rows.count < next.lines.count {
                let row = WishRow()
                sheet.addSubview(row)
                sheet.rows.append(row)
            }
            for (row, line) in zip(rows, next.lines) {
                row.configure(line, animated: !changed && !reduced)
            }
            let old = sheet.bound
            if old?.name != next.name || old?.cue != next.cue || old?.role != next.role
                || old?.instruction != next.instruction
                || old?.lines.map(\.displayText) != next.lines.map(\.displayText)
            {
                sheet.layoutKey = nil
            }
            sheet.bound = next
        }
        reading = next
        if changed || sheet.layoutKey == nil { reflow() }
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
        var qaPeekMatches: Bool {
            guard let spoken = peekScroll.accessibilityElements as? [UIButton],
                spoken.elementsEqual(visibleCells, by: { $0 === $1 }),
                visibleCells.count == peek.rows.count
            else { return false }
            return zip(visibleCells, peek.rows).allSatisfy { cell, row in
                cell.current == row && cell.readable && cell.accessibilityLabel == row.spoken
            }
        }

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
            let ticket = button === singleUndo || button === pairedUndo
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
        defer { bindPaper() }
        peekBar = nil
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
        let key = DetailSheet.Layout(
            lane: lane, width: w, size: size, category: traits.preferredContentSizeCategory,
            hints: !hintButton.isHidden, undo: !undoButton.isHidden)
        let buttons = [undoButton, hintButton].filter { !$0.isHidden }
        if sheet.layoutKey == key {
            if frame != sheet.pageFrame { frame = sheet.pageFrame }
            tools(buttons, width: body, y: sheet.frame.maxY + 3, size: size)
            narration.accessibilityFrameInContainerSpace = sheet.frame
            accessibilityElements = [narration as Any] + buttons.map { $0 as Any }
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
        let footer: CGFloat = buttons.isEmpty ? 0 : 47
        let h = min(lane.height, length + footer + 19)
        frame = CGRect(x: lane.minX, y: lane.maxY - h, width: w, height: h)
        sheet.frame = CGRect(x: 5, y: 10, width: body, height: max(1, h - footer - 19))
        sheet.contentSize = CGSize(width: body, height: length)
        sheet.isScrollEnabled = length > sheet.bounds.height
        tools(buttons, width: body, y: sheet.frame.maxY + 3, size: size)
        narration.accessibilityFrameInContainerSpace = sheet.frame
        accessibilityElements = [narration as Any] + buttons.map { $0 as Any }
        sheet.layoutKey = key
        sheet.pageFrame = frame
    }

    // Only the paper, shadow and pin depend solely on the surface size.
    // Labels, tools and rule marks stay live in their own accessible views.
    private struct PaperSize: Hashable {
        let width, height, scale: CGFloat
    }

    private var paperPages = [PaperSize: UIImage]()
    private var paperPixels: CGFloat = 0
    private var paperScale: CGFloat = 0
    private var paperLaneHeight: CGFloat = 0
    private var paperSize: PaperSize {
        PaperSize(width: bounds.width, height: bounds.height, scale: contentScaleFactor)
    }

    // A return to the list can follow selection on the very next turn.
    // Give Core Animation the exact prepared pixels without copying them
    // into a fresh backing context. An unfamiliar size uses draw(_:) below.
    private func bindPaper() {
        guard let surface = layer as? NoteSurface else { return }
        let key = paperSize
        guard let image = paperPages[key]?.cgImage else {
            surface.page = nil
            return
        }
        surface.page = (image, bounds.size, key.scale)
    }

    private func preparePaper() {
        let key = paperSize
        guard !Art.playing, key.width > 0, key.height > 24, key.scale > 0,
            paperPages.count < 12, paperPages[key] == nil
        else { return }
        let pixels = ceil(key.width * key.scale) * ceil(key.height * key.scale)
        guard paperPixels + pixels <= 4194304 else { return }
        let span = ClarityTiming.begin("Entry paper")
        defer { span.end() }
        Art.rendering()
        let format = UIGraphicsImageRendererFormat()
        format.scale = key.scale
        format.opaque = false
        format.preferredRange = .standard
        let renderer = UIGraphicsImageRenderer(size: bounds.size, format: format)
        let image = renderer.image { context in paintPaper(context.cgContext) }
        paperPages[key] = image
        bindPaper()
        paperPixels += pixels
    }

    private func paintPaper(_ g: CGContext) {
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

    override func draw(_ rect: CGRect) {
        guard let g = UIGraphicsGetCurrentContext(), bounds.height > 24 else { return }
        let span = ClarityTiming.begin("Note paper draw")
        defer { span.end() }
        if let image = paperPages[paperSize] {
            image.draw(in: bounds)
        } else {
            // Rotation or changed Dynamic Type can introduce another size.
            // Draw into UIKit's supplied context without allocating a new bitmap.
            let fallback = ClarityTiming.begin("Note paper fallback")
            defer { fallback.end() }
            paintPaper(g)
        }
    }
}
