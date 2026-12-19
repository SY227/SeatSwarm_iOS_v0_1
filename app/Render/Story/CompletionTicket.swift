import Accessibility
import UIKit

/// The digits and lanterns describe the same committed riders. A hover only appends a forecast.
final class CompletionTicket: UIView, AXCustomContentProvider {
    /// UIKit retains the paper in the parent backing store. The receipt,
    /// gauge and stamps have their own transparent ink.
    private final class Ink: UIView {
        weak var ticket: CompletionTicket?
        var receiptOnly = false

        override func draw(_ rect: CGRect) {
            guard let g = UIGraphicsGetCurrentContext() else { return }
            ticket?.drawInk(in: g, receiptOnly: receiptOnly)
        }
    }

    private struct CountKey: Hashable {
        let happy, total: Int
        let projection: String?
        let width: CGFloat
    }

    private let ink = Ink(frame: .zero)
    private let strip = Ink(frame: .zero)
    private let lanterns = Species.allCases.map { _ in (dim: Lantern(false), lit: Lantern(true)) }
    private let regular = Stationery.font(27, .heavy)
    private let condensed = UIFont(name: "AvenirNextCondensed-Bold", size: 22) ?? Stationery.font(22, .heavy)
    private let arrow = NSAttributedString(
        string: " → ", attributes: [.font: Stationery.font(14, .black), .foregroundColor: Stationery.teal])
    private var counts = [CountKey: NSAttributedString]()
    private var preparedCast: (total: Int, width: CGFloat)?
    private var displayed: CountKey?
    var onStamp: (() -> Void)?
    private let heading = UILabel()
    private let forecast: UILabel
    private var count: UILabel
    private var committed = [Int: (total: Int, label: UILabel)]()
    private let moves = UILabel()
    var mastery = Set<MasteryStamp>() {
        didSet {
            guard mastery != oldValue else { return }
            setNeedsLayout()
            ink.setNeedsDisplay()
            updateSpoken()
        }
    }
    var rushClock: RushClock? {
        didSet {
            guard oldValue != rushClock else { return }
            // Advance the printed gauge by whole notches. Redrawing the
            // ticket on every simulation tick would churn its backing store.
            if (oldValue == nil) != (rushClock == nil) { setNeedsLayout() }
            let change = oldValue?.granted != rushClock?.granted
            if change || Self.notches(oldValue) != Self.notches(rushClock) {
                ink.setNeedsDisplay()
            }
            if change || Self.timeHint(oldValue) != Self.timeHint(rushClock) { updateSpoken() }
        }
    }
    private(set) var receipt: MoveReceipt?
    var accessibilityCustomContent: [AXCustomContent]!
    private var lights: [Bool] = []
    private var current = 0
    private var preview: PreviewState = .none
    private var textWidth: CGFloat = 0
    private var stamped: Bool { !lights.isEmpty && current == lights.count }

    init() {
        let initial = UILabel()
        forecast = initial
        count = initial
        super.init(frame: .zero)
        accessibilityIdentifier = "ride.completion"
        isAccessibilityElement = true
        accessibilityTraits = [.staticText, .updatesFrequently]
        isUserInteractionEnabled = false
        backgroundColor = .clear
        clipsToBounds = true
        isOpaque = false
        contentMode = .redraw
        // A change of scenery can change the lanterns without a single
        // move. Retain the dotted strip until the receipt actually changes.
        strip.receiptOnly = true
        for layer in [ink, strip] {
            layer.ticket = self
            layer.contentMode = .redraw
            layer.isOpaque = false
            layer.isUserInteractionEnabled = false
            layer.isAccessibilityElement = false
            addSubview(layer)
        }
        for pair in lanterns {
            addSubview(pair.dim)
            addSubview(pair.lit)
        }
        heading.text = "Happy now"
        heading.font = Stationery.font(11.5, .bold)
        heading.textColor = Stationery.toast
        heading.textAlignment = .center
        count.accessibilityIdentifier = "ride.count"
        count.textAlignment = .center
        addSubview(heading)
        addSubview(count)
        moves.text = "Moves · dots = par"
        moves.font = Stationery.font(11.5, .bold)
        moves.textColor = Stationery.teal
        moves.textAlignment = .center
        moves.isAccessibilityElement = false
        addSubview(moves)
    }
    required init?(coder: NSCoder) { nil }

    func place(in window: PlayWindow) {
        let lane = window.right
        let tablet = traitCollection.userInterfaceIdiom == .pad && lane.width >= 150
        let w = min(tablet ? 150 : 112, lane.width)
        let h = min(tablet ? 116 : 108, lane.height)
        let title = w >= 135 ? "Moves · dots = par" : "Dots = par"
        if moves.text != title { moves.text = title }
        let size: CGFloat = tablet ? 14 : 11.5
        if moves.font.pointSize != size {
            moves.font = Stationery.font(size, .bold)
            heading.font = moves.font
        }
        let box = CGRect(x: lane.maxX - w, y: lane.maxY - h, width: w, height: h)
        if frame != box { frame = box }
        if !Art.playing && w > 0 && h > 0 { layer.displayIfNeeded() }
    }

    func update(_ reading: RuleReadout, reduced: Bool, room: State) {
        let standing = MoveReceipt(room)
        let changedMoves = receipt != standing
        let changedLights = lights != reading.pips
        let changedPreview = preview != reading.preview
        let changedTotal = lights.count != reading.pips.count
        let changedCount = current != reading.happy || changedTotal || displayed == nil
        guard changedMoves || changedLights || changedPreview || changedCount else { return }
        if changedMoves {
            let newMoves = receipt?.moves != standing.moves
            receipt = standing
            strip.setNeedsDisplay()
            if newMoves { updateSpoken() }
        }
        let changed = !lights.isEmpty && current != reading.happy
        let wasStamped = stamped
        let emptyChanged = lights.isEmpty != reading.pips.isEmpty
        let started = !lights.isEmpty && !wasStamped
        current = reading.happy
        preview = reading.preview
        if changedLights { showLanterns(reading.pips) }
        lights = reading.pips
        if changedCount { accessibilityLabel = "\(current) of \(lights.count) riders happy" }
        if changedPreview || (changedTotal && reading.previewHappy != nil) {
            switch preview {
            case .none: accessibilityValue = nil
            case .exact(let number): accessibilityValue = "Preview. \(number) of \(lights.count) riders happy"
            case .uncertain(let reason): accessibilityValue = "Preview uncertain. " + reason.spoken
            }
        }
        if changedCount || changedPreview { typeset() }
        if wasStamped != stamped { setNeedsLayout() }
        // Lanterns and the move receipt already have independent surfaces.
        if wasStamped != stamped || emptyChanged { ink.setNeedsDisplay() }
        if changed && !reduced { Stationery.squash(count, beat: 0.09, follow: false) }
        if started && stamped && superview != nil { onStamp?() }
    }

    /// Switch only the riders whose status changed. Both faces of each
    /// lantern stay in the same position until the cast or ticket resizes.
    private func showLanterns(_ next: [Bool]) {
        let resized = lights.count != next.count
        if resized { setNeedsLayout() }
        for (i, pair) in lanterns.enumerated() {
            guard resized || (i < next.count && lights[i] != next[i]) else { continue }
            let hideDim = i >= next.count || next[i]
            let hideLit = i >= next.count || !next[i]
            if pair.dim.isHidden != hideDim { pair.dim.isHidden = hideDim }
            if pair.lit.isHidden != hideLit { pair.lit.isHidden = hideLit }
        }
    }

    private func updateSpoken() {
        guard let receipt else { return }
        let entry = AXCustomContent(label: "Moves", value: receipt.spoken)
        entry.importance = .high
        var entries = [entry]
        let hint: String
        if let time = Self.timeHint(rushClock) {
            let prefix = rushClock?.granted == true ? "Ripple grace added. " : ""
            let clock = AXCustomContent(label: "Wave", value: prefix + time)
            clock.importance = .high
            entries.append(clock)
            hint = "Make riders happy before the gauge empties."
        } else {
            hint = "Dotted outlines show par. Lanterns reward time to all happy."
        }
        if accessibilityHint != hint { accessibilityHint = hint }
        if !mastery.isEmpty {
            entries.append(AXCustomContent(label: "Stamps", value: Self.stampLabel(mastery)))
        }
        accessibilityCustomContent = entries
    }

    private func digits(_ value: Int, of total: Int, font: UIFont) -> NSMutableAttributedString {
        NSMutableAttributedString(
            string: "\(value)/\(total)", attributes: [.font: font, .foregroundColor: Stationery.ink])
    }

    /// Prepare every committed label for this cast, including zero. The
    /// visible count, its spoken value and any forecast remain untouched.
    func prepareCounts() {
        let total = lights.count
        guard !Art.playing, total > 0, !count.bounds.isEmpty else { return }
        let span = ClarityTiming.begin("Entry ticket counts")
        defer { span.end() }
        for pair in lanterns.prefix(total) {
            pair.dim.layer.displayIfNeeded()
            pair.lit.layer.displayIfNeeded()
        }
        // Eight riders have at most 90 distinct previews. Measure and kern
        // those strings here, before a finger first crosses another seat.
        let width = bounds.width
        if preparedCast?.total != total || preparedCast?.width != width {
            counts.removeAll(keepingCapacity: true)
            for happy in 0...total {
                for target in -1...total {
                    let projection = target < 0 ? "~" : "\(target)/\(total)"
                    let key = CountKey(happy: happy, total: total, projection: projection, width: width)
                    _ = formattedCount(key)
                }
            }
            preparedCast = (total, width)
        }
        if forecast !== count {
            let key = CountKey(happy: current, total: total, projection: "~", width: width)
            forecast.attributedText = formattedCount(key)
            forecast.frame = count.frame
            forecast.layoutIfNeeded()
            forecast.layer.displayIfNeeded()
        }
        for number in 0...total {
            let previous = committed[number]
            let label = previous?.label ?? UILabel()
            guard label !== count else { continue }
            label.isHidden = true
            if label.superview == nil {
                label.textAlignment = .center
                label.isAccessibilityElement = false
                addSubview(label)
            }
            if previous?.total != total {
                label.attributedText = digits(number, of: total, font: regular)
                committed[number] = (total, label)
            }
            label.frame = count.frame
            label.layoutIfNeeded()
            label.layer.displayIfNeeded()
        }
    }

    /// Forecasts share a single width-sensitive label. A change of cast
    /// during play can still use the same bounded set of committed labels.
    private func showCount(_ next: UILabel) {
        guard count !== next else { return }
        if next.superview == nil {
            next.textAlignment = .center
            addSubview(next)
        }
        if next.frame != count.frame { next.frame = count.frame }
        count.accessibilityIdentifier = nil
        count.isHidden = true
        count = next
        count.accessibilityIdentifier = "ride.count"
        count.isHidden = false
    }

    private func typeset() {
        textWidth = bounds.width
        let projection: String?
        switch preview {
        case .none: projection = nil
        case .exact(let number): projection = "\(number)/\(lights.count)"
        case .uncertain: projection = "~"
        }
        let key = CountKey(happy: current, total: lights.count, projection: projection, width: bounds.width)
        if key == displayed { return }
        displayed = key
        if projection == nil {
            let saved = committed[current]
            showCount(saved?.label ?? UILabel())
            if saved?.total == lights.count { return }
            committed[current] = (lights.count, count)
        } else {
            showCount(forecast)
        }
        let formatted = formattedCount(key)
        count.attributedText = formatted
    }

    private func formattedCount(_ key: CountKey) -> NSAttributedString {
        if let hit = counts[key] { return hit }
        let projection = key.projection
        let face = projection == nil ? regular : condensed
        let digits = self.digits(key.happy, of: key.total, font: face)
        if let projection {
            digits.append(arrow)
            digits.append(
                NSAttributedString(
                    string: projection,
                    attributes: [
                        .font: condensed, .strokeColor: Stationery.teal, .strokeWidth: 4.6,
                        .foregroundColor: Stationery.teal,
                    ]))
            let overflow = digits.size().width - max(71, key.width - 15)
            if overflow > 0 {
                digits.addAttribute(
                    .kern, value: -overflow / CGFloat(digits.length) - 0.1,
                    range: NSRange(location: 0, length: digits.length))
            }
        }
        let formatted = NSAttributedString(attributedString: digits)
        // Cap all retained values even across size changes and rider arrivals.
        if counts.count >= 100 { counts.removeAll(keepingCapacity: true) }
        counts[key] = formatted
        return formatted
    }

    override func layoutSubviews() {
        let span = ClarityTiming.begin("Ticket layout")
        defer { span.end() }
        super.layoutSubviews()
        if ink.frame != bounds { ink.frame = bounds }
        if strip.frame != bounds { strip.frame = bounds }
        let hideStrip = !mastery.isEmpty || rushClock != nil
        if strip.isHidden != hideStrip { strip.isHidden = hideStrip }
        let compact = bounds.height < 99 || bounds.width < 96
        if heading.isHidden != compact { heading.isHidden = compact }
        if !lights.isEmpty {
            let pitch = min(13, (bounds.width - 17) / CGFloat(lights.count))
            let first = (bounds.width + 6) / 2 - pitch * CGFloat(lights.count - 1) / 2
            for (i, pair) in lanterns.prefix(lights.count).enumerated() {
                let point = CGPoint(x: first + CGFloat(i) * pitch, y: compact ? 41 : 54)
                if pair.dim.center != point { pair.dim.center = point }
                if pair.lit.center != point { pair.lit.center = point }
            }
        }
        let hideMoves = bounds.height < 85 || hideStrip
        if moves.isHidden != hideMoves { moves.isHidden = hideMoves }
        let moveBox = CGRect(x: 11, y: bounds.height - 42, width: bounds.width - 16, height: 15)
        let titleBox = CGRect(x: 11, y: 5, width: bounds.width - (stamped ? 31 : 16), height: 15)
        let countBox = CGRect(x: 11, y: compact ? 3 : 17, width: bounds.width - 15, height: 33)
        if moves.frame != moveBox { moves.frame = moveBox }
        if heading.frame != titleBox { heading.frame = titleBox }
        if count.frame != countBox { count.frame = countBox }
        if bounds.width != textWidth { typeset() }
    }

    override func draw(_ rect: CGRect) {
        let span = ClarityTiming.begin("Ticket paper")
        defer { span.end() }
        guard let g = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width
        let h = bounds.height
        let stub = UIBezierPath()
        stub.move(to: CGPoint(x: 2, y: 3))
        stub.addLine(to: CGPoint(x: w - 10, y: 3))
        stub.addQuadCurve(to: CGPoint(x: w - 2, y: 11), controlPoint: CGPoint(x: w - 2, y: 3))
        stub.addLine(to: CGPoint(x: w - 2, y: h - 12))
        stub.addQuadCurve(to: CGPoint(x: w - 10, y: h - 4), controlPoint: CGPoint(x: w - 2, y: h - 4))
        stub.addLine(to: CGPoint(x: 2, y: h - 4))
        for i in 0..<8 {
            let step = (h - 7) / 8
            let y = h - 4 - CGFloat(i) * step
            stub.addLine(to: CGPoint(x: 2, y: y - step * 0.23))
            stub.addQuadCurve(
                to: CGPoint(x: 2, y: y - step * 0.77), controlPoint: CGPoint(x: 6, y: y - step * 0.5))
        }
        stub.close()
        Stationery.parchment(stub, in: bounds, context: g)
        let seam = UIBezierPath()
        seam.move(to: CGPoint(x: 8.5, y: 5))
        seam.addLine(to: CGPoint(x: 8.5, y: h - 6))
        seam.setLineDash([2.5, 2.5], count: 2, phase: 0)
        Stationery.toast.withAlphaComponent(0.55).setStroke()
        seam.stroke()
    }

    private func drawInk(in g: CGContext, receiptOnly: Bool) {
        let span = ClarityTiming.begin("Ticket ink")
        defer { span.end() }
        let w = bounds.width
        let h = bounds.height
        let center: CGFloat = heading.isHidden ? 41 : 54
        if receiptOnly {
            guard let receipt else { return }
            let start = moves.isHidden ? center + 10 : h - 26
            let box = CGRect(x: 12, y: start, width: w - 19, height: h - 8 - start)
            punches(receipt, in: box, context: g)
            return
        }
        if stamped { stamp(at: CGPoint(x: w - 12, y: 13)) }
        guard !lights.isEmpty else { return }
        let foot = CGRect(x: 12, y: center + 10, width: w - 19, height: h - center - 18)
        if let rushClock {
            gauge(rushClock, in: foot)
        } else if !mastery.isEmpty {
            Self.printStamps(mastery, in: foot, context: g)
        }
    }

    private static func notches(_ clock: RushClock?) -> Int {
        guard let clock else { return -1 }
        let span = clock.initialTicks + RippleBonus.calming.graceTicks
        return (clock.remainingTicks * 64 + span - 1) / max(1, span)
    }

    private static func timeHint(_ clock: RushClock?) -> String? {
        guard let clock else { return nil }
        if clock.expired { return "Time up." }
        return clock.remainingTicks * 4 <= clock.initialTicks ? "Time low." : "Time remaining."
    }

    /// The unfilled end of the gauge reserves room for a Calming Ripple.
    private func gauge(_ clock: RushClock, in box: CGRect) {
        guard box.height >= 6, box.width > 8 else { return }
        let height = min(10, box.height)
        let track = CGRect(x: box.minX, y: box.midY - height / 2, width: box.width, height: height)
        let outline = UIBezierPath(roundedRect: track, cornerRadius: height / 2)
        Stationery.fill(outline, Stationery.paper, rim: Stationery.toast, width: 1)
        let length = (box.width - 4) * CGFloat(Self.notches(clock)) / 64
        guard length > 0 else { return }
        let bar = CGRect(x: track.minX + 2, y: track.minY + 2, width: length, height: height - 4)
        let fill = UIBezierPath(roundedRect: bar, cornerRadius: min(length, height - 4) / 2)
        Stationery.fill(fill, clock.granted ? Stationery.pine : Stationery.teal)
    }

    /// Dotted par slots and filled holes occupy the paper below the lanterns.
    /// Extra moves add paper punches in the same ink, without a warning state.
    private func punches(_ receipt: MoveReceipt, in box: CGRect, context: CGContext) {
        let total = receipt.slots.count
        guard total > 0, box.width > 0, box.height > 0 else { return }
        let ideal = sqrt(box.width * box.height / CGFloat(total))
        let columns = min(total, max(1, Int(ceil(box.width / min(9, ideal)))))
        let rows = (total + columns - 1) / columns
        let pitch = min(9, box.width / CGFloat(columns), box.height / CGFloat(rows))
        let radius = pitch * 0.39
        context.saveGState()
        defer { context.restoreGState() }
        context.setStrokeColor(Stationery.toast.cgColor)
        context.setFillColor(Stationery.teal.cgColor)
        context.setLineWidth(min(1, pitch * 0.14))
        context.setLineCap(.round)
        context.setLineDash(phase: 0, lengths: [0.1, radius * 0.9])
        for slot in receipt.slots {
            let row = slot / columns
            let col = slot % columns
            let x = box.midX + (CGFloat(col) - CGFloat(columns - 1) / 2) * pitch
            let y = box.midY + (CGFloat(row) - CGFloat(rows - 1) / 2) * pitch
            let dot = CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)
            if receipt.dotted(slot) { context.strokeEllipse(in: dot) }
            if receipt.punched(slot) {
                let inset = receipt.dotted(slot) ? pitch * 0.12 : 0
                context.fillEllipse(in: dot.insetBy(dx: inset, dy: inset))
            }
        }
    }

    private final class Lantern: UIView {
        let lit: Bool

        init(_ lit: Bool) {
            self.lit = lit
            super.init(frame: CGRect(x: 0, y: 0, width: 16, height: 16))
            isOpaque = false
            isHidden = true
            isUserInteractionEnabled = false
            isAccessibilityElement = false
            setNeedsDisplay()
        }
        required init?(coder: NSCoder) { nil }

        override func draw(_ rect: CGRect) {
            let span = ClarityTiming.begin("Ticket ink")
            defer { span.end() }
            CompletionTicket.lantern(at: CGPoint(x: bounds.midX, y: bounds.midY), lit: lit)
        }
    }

    private static func lantern(at point: CGPoint, lit: Bool) {
        let rim = lit ? Stationery.toast : Stationery.ink.withAlphaComponent(0.46)
        let base = CGRect(x: point.x - 4, y: point.y - 4.5, width: 8, height: 9)
        if lit {
            let halo = UIBezierPath(ovalIn: base.insetBy(dx: -2, dy: -2))
            Stationery.fill(halo, Art.gold.withAlphaComponent(0.5))
        }
        let hoop = UIBezierPath(roundedRect: base, cornerRadius: 3.5)
        Stationery.fill(hoop, lit ? Art.gold : Stationery.paper, rim: rim, width: 1)
        for dy: CGFloat in [-5.25, 4.0] {
            let cap = CGRect(x: point.x - 2.2, y: point.y + dy, width: 4.4, height: 1.25)
            Stationery.fill(UIBezierPath(roundedRect: cap, cornerRadius: 0.5), rim)
        }
        if lit {
            let wick = UIBezierPath(ovalIn: base.insetBy(dx: 2.2, dy: 1.5))
            Stationery.fill(wick, Stationery.paper, rim: Art.coral, width: 0.8)
        }
    }

    private func stamp(at point: CGPoint) {
        let seal = UIBezierPath(
            ovalIn: CGRect(x: point.x - 7, y: point.y - 7, width: 14, height: 14))
        Stationery.fill(seal, Stationery.pine.withAlphaComponent(0.09), rim: Stationery.pine, width: 1.25)
        let mark = UIBezierPath()
        mark.move(to: CGPoint(x: point.x - 4, y: point.y + 0.5))
        mark.addLine(to: CGPoint(x: point.x - 1.5, y: point.y + 3.5))
        mark.addLine(to: CGPoint(x: point.x + 4, y: point.y - 3.5))
        mark.lineWidth = 2
        mark.lineCapStyle = .round
        mark.lineJoinStyle = .round
        Stationery.pine.setStroke()
        mark.stroke()
    }

    static func stampLabel(_ stamps: Set<MasteryStamp>) -> String {
        MasteryStamp.allCases.filter { stamps.contains($0) }.map {
            switch $0 {
            case .par: return "Par without undo"
            case .ripple: return "Calming Ripple"
            case .remix: return "Venue Remix"
            }
        }.joined(separator: ", ")
    }

    /// Reprint the same ink on the result card where it cannot be obscured
    /// by the dimming layer. The moving ticket draws directly in its context.
    final class StampStrip: UIView {
        private let stamps: Set<MasteryStamp>

        init(_ stamps: Set<MasteryStamp>) {
            self.stamps = stamps
            super.init(frame: .zero)
            contentMode = .redraw
            isOpaque = false
            isAccessibilityElement = true
            accessibilityLabel = CompletionTicket.stampLabel(stamps)
        }
        required init?(coder: NSCoder) { nil }

        override var intrinsicContentSize: CGSize { CGSize(width: CGFloat(stamps.count) * 36, height: 36) }

        override func draw(_ rect: CGRect) {
            guard let g = UIGraphicsGetCurrentContext() else { return }
            CompletionTicket.printStamps(stamps, in: bounds, context: g)
        }
    }

    private static func printStamps(_ stamps: Set<MasteryStamp>, in box: CGRect, context: CGContext) {
        guard !stamps.isEmpty, box.width > 0, box.height > 0 else { return }
        let ordered = MasteryStamp.allCases.filter { stamps.contains($0) }
        let pitch = min(36, box.height, box.width / CGFloat(ordered.count))
        let first = box.midX - pitch * CGFloat(ordered.count - 1) / 2
        for (index, stamp) in ordered.enumerated() {
            context.saveGState()
            context.translateBy(x: first + CGFloat(index) * pitch, y: box.midY)
            context.scaleBy(x: pitch / 36, y: pitch / 36)
            context.rotate(by: index.isMultiple(of: 2) ? -0.1 : 0.1)
            let color: UIColor
            let mark = UIBezierPath()
            switch stamp {
            case .par:
                color = Stationery.pine
                for radius: CGFloat in [3, 8] {
                    let ring = CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius)
                    mark.append(UIBezierPath(ovalIn: ring))
                }
            case .ripple:
                color = Stationery.teal
                for y: CGFloat in [-5, 0, 5] {
                    mark.move(to: CGPoint(x: -8, y: y))
                    mark.addCurve(
                        to: CGPoint(x: 8, y: y), controlPoint1: CGPoint(x: -3, y: y - 5),
                        controlPoint2: CGPoint(x: 3, y: y + 5))
                }
            case .remix:
                color = Stationery.toast
                for direction: CGFloat in [-1, 1] {
                    mark.move(to: CGPoint(x: -7, y: -5 * direction))
                    mark.addCurve(
                        to: CGPoint(x: 7, y: 5 * direction), controlPoint1: CGPoint(x: 0, y: -5 * direction),
                        controlPoint2: CGPoint(x: 0, y: 5 * direction))
                    mark.addLine(to: CGPoint(x: 5, y: 2 * direction))
                    mark.move(to: CGPoint(x: 7, y: 5 * direction))
                    mark.addLine(to: CGPoint(x: 4, y: 7 * direction))
                }
            }
            let seal = UIBezierPath(ovalIn: CGRect(x: -14, y: -14, width: 28, height: 28))
            Stationery.fill(seal, color.withAlphaComponent(0.08), rim: color, width: 1.6)
            mark.lineWidth = 2.25
            mark.lineCapStyle = .round
            mark.lineJoinStyle = .round
            color.setStroke()
            mark.stroke()
            context.restoreGState()
        }
    }
}
