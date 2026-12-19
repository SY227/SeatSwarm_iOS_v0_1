import UIKit

/// These ticket controls share the top margin with the arrival card.
final class RideTicket: UIControl {
    init(_ name: String, symbol: String, id: String) {
        super.init(frame: .zero)
        accessibilityIdentifier = id
        accessibilityLabel = name
        accessibilityTraits = .button
        isAccessibilityElement = true
        backgroundColor = .clear
        isOpaque = false
        let icon = UIImageView(
            image: UIImage(
                systemName: symbol,
                withConfiguration:
                    UIImage.SymbolConfiguration(pointSize: 19, weight: .black)))
        icon.tintColor = RideCard.ink
        icon.contentMode = .center
        icon.frame = CGRect(x: 1, y: 0, width: 46, height: 48)
        addSubview(icon)
        if id == "journey.fast" {
            let caption = UILabel(frame: CGRect(x: 47, y: 0, width: 80, height: 48))
            caption.text = "Hold to hurry"
            caption.font = .systemFont(ofSize: 13, weight: .bold)
            caption.adjustsFontSizeToFitWidth = true
            caption.textAlignment = .center
            caption.textColor = RideCard.ink
            addSubview(caption)
        }
        layer.shadowRadius = 4
        layer.shadowOpacity = 0.24
        layer.shadowOffset = CGSize(width: 0, height: 3)
    }
    required init?(coder: NSCoder) { nil }
    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.72 : 1 } }
    override func draw(_ rect: CGRect) {
        let shape = UIBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 4), cornerRadius: 8)
        for x in [2, bounds.width - 2] {
            shape.append(UIBezierPath(ovalIn: CGRect(x: x - 4, y: 20, width: 8, height: 8)))
        }
        let g = UIGraphicsGetCurrentContext()
        g?.saveGState()
        g?.clip(to: bounds.insetBy(dx: 2, dy: 0))
        shape.usesEvenOddFillRule = true
        Art.gold.setFill()
        shape.fill()
        g?.restoreGState()
        let perforation = UIBezierPath()
        perforation.move(to: CGPoint(x: 47, y: 7))
        perforation.addLine(to: CGPoint(x: 47, y: 41))
        perforation.setLineDash([2, 2], count: 2, phase: 0)
        RideCard.ink.withAlphaComponent(0.45).setStroke()
        perforation.stroke()
    }
}

/// Only the noninteractive arrival card appears alongside play. Other cards pause the room.
final class RideCard: UIView {
    static let ink = UIColor(red: 0.045, green: 0.21, blue: 0.23, alpha: 1)
    let panel = UIView()
    private let stack = UIStackView()
    private let banner: Bool
    private var journeyTicket: JourneyTicket?
    private var timer: Timer?
    private var elapsed: TimeInterval = 0
    private var last: TimeInterval?
    private var completion: (() -> Void)?
    init(frame: CGRect, banner: Bool = false) {
        self.banner = banner
        super.init(frame: frame)
        if banner {
            accessibilityIdentifier = "journey.entry"
            panel.clipsToBounds = true
        } else {
            autoresizingMask = [.flexibleWidth, .flexibleHeight]
        }
        accessibilityViewIsModal = !banner
        isUserInteractionEnabled = !banner
        backgroundColor = banner ? .clear : Self.ink.withAlphaComponent(0.63)
        panel.backgroundColor = Art.ivory
        panel.layer.cornerRadius = banner ? 16 : 24
        panel.layer.cornerCurve = .continuous
        panel.layer.borderColor = Art.gold.cgColor
        panel.layer.borderWidth = 2
        panel.layer.shadowOpacity = 0.21
        panel.layer.shadowRadius = 9
        panel.layer.shadowOffset = CGSize(width: 0, height: 5)
        addSubview(panel)
        stack.axis = .vertical
        stack.spacing = banner ? 1 : 8
        panel.addSubview(stack)
    }
    required init?(coder: NSCoder) { nil }
    deinit { timer?.invalidate() }
    func installTicket(
        price: String?, buy: @escaping () -> Void, restore: @escaping () -> Void, back: @escaping () -> Void
    ) {
        let ticket = JourneyTicket(price: price, buy: buy, restore: restore, back: back)
        journeyTicket?.removeFromSuperview()
        journeyTicket = ticket
        panel.addSubview(ticket)
        accessibilityIdentifier = "journey.ticket"
        setNeedsLayout()
    }
    func updateTicketPrice(_ price: String?) {
        journeyTicket?.setPrice(price)
        setNeedsLayout()
    }
    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if journeyTicket != nil { setNeedsLayout() }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        if let journeyTicket {
            journeyTicket.arrange(in: bounds.inset(by: safeAreaInsets), panel: panel)
            return
        }
        if banner {
            let w = min(330, bounds.width)
            let h = min(40, bounds.height)
            panel.frame = CGRect(x: bounds.midX - w / 2, y: bounds.midY - h / 2, width: w, height: h)
            stack.frame = panel.bounds.insetBy(dx: 12, dy: 3)
            return
        }
        let safe = bounds.inset(by: safeAreaInsets)
        let w = max(150, min(385, safe.width - 32))
        let inset: CGFloat = 17
        let h =
            stack.systemLayoutSizeFitting(
                CGSize(width: w - inset * 2, height: 0),
                withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
            ).height + inset * 2
        panel.frame = CGRect(x: safe.midX - w / 2, y: safe.midY - h / 2, width: w, height: h)
        stack.frame = panel.bounds.insetBy(dx: inset, dy: inset)
    }
    func line(_ value: String, size: CGFloat = 23, detail: Bool = false) {
        let label = UILabel()
        label.text = value
        label.textColor = detail ? Art.teal : Self.ink
        let font = UIFont.systemFont(ofSize: size, weight: detail ? .medium : .bold)
        label.font = UIFont(
            descriptor: font.fontDescriptor.withDesign(detail ? .rounded : .serif) ?? font.fontDescriptor,
            size: size)
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.63
        label.numberOfLines = detail && !banner ? 2 : 1
        stack.addArrangedSubview(label)
    }
    @discardableResult
    func action(_ text: String, _ sym: String, primary: Bool = false, work: @escaping () -> Void) -> UIButton
    {
        let button = UIButton(type: .system)
        var style = UIButton.Configuration.filled()
        style.title = text
        style.image = UIImage(systemName: sym)
        style.imagePadding = 9
        style.cornerStyle = .capsule
        style.baseForegroundColor = primary ? Self.ink : Art.ivory
        style.baseBackgroundColor = primary ? Art.gold : Self.ink
        button.configuration = style
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        button.addAction(UIAction { _ in work() }, for: .touchUpInside)
        stack.addArrangedSubview(button)
        return button
    }

    func inviteNext(_ button: UIButton, destination: String?, reduced: Bool) {
        if let destination, var style = button.configuration,
            !traitCollection.preferredContentSizeCategory.isAccessibilityCategory,
            (destination as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 14)]).width
                <= min(230, bounds.width - 160)
        {
            style.subtitle = destination
            style.titleAlignment = .center
            style.titlePadding = 0
            style.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
            button.configuration = style
        }
        button.configurationUpdateHandler = { control in
            control.alpha = control.isHighlighted ? 0.72 : 1
        }
        guard !reduced && !UIAccessibility.isReduceMotionEnabled else { return }
        let pulse = CABasicAnimation(keyPath: "transform.scale")
        pulse.fromValue = 1
        pulse.toValue = 1.024
        pulse.duration = 1.1
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        button.layer.add(pulse, forKey: "nextStop")
    }
    func goal(_ title: String) {
        line(title, size: 20)
        panel.isAccessibilityElement = true
        panel.accessibilityLabel = title
    }
    func festivalGoal() {
        line("Gold lanterns light the festival: \(Journey.lanternGoal) needed", size: 15, detail: true)
    }
    func mastery(_ stamps: Set<MasteryStamp>) {
        guard !stamps.isEmpty else { return }
        stack.addArrangedSubview(CompletionTicket.StampStrip(stamps))
    }
    func lanterns(_ count: Int, stamps: Set<MasteryStamp> = []) {
        let row = UIStackView()
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.isAccessibilityElement = true
        row.accessibilityLabel = "\(count) of 3 lanterns"
        let url = Bundle.main.url(forResource: "Lantern", withExtension: "png", subdirectory: "Assets/Props")
        let art = url.flatMap { try? Data(contentsOf: $0) }.flatMap { UIImage(data: $0) }
        for i in 0..<3 {
            let lamp = UIImageView(image: art)
            lamp.alpha = i < count ? 1 : 0.2
            lamp.contentMode = .scaleAspectFit
            row.addArrangedSubview(lamp)
        }
        if !stamps.isEmpty {
            row.accessibilityLabel = "\(count) of 3 lanterns. " + CompletionTicket.stampLabel(stamps)
            row.addArrangedSubview(CompletionTicket.StampStrip(stamps))
        }
        row.heightAnchor.constraint(equalToConstant: 70).isActive = true
        stack.addArrangedSubview(row)
    }
    func after(_ seconds: TimeInterval, skippable: Bool = false, then: @escaping () -> Void) {
        completion = then
        if skippable {
            addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(advance)))
            accessibilityTraits.insert(.button)
            accessibilityHint = "Double tap to continue"
        }
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] clock in
            guard let self, self.superview != nil else { clock.invalidate(); return }
            let now = ProcessInfo.processInfo.systemUptime
            defer { self.last = now }
            guard self.window?.windowScene?.activationState == .foregroundActive,
                self.bounds.width > self.bounds.height
            else { return }
            self.elapsed += min(0.1, now - (self.last ?? now))
            if self.elapsed >= seconds { self.advance() }
        }
    }
    @objc private func advance() {
        timer?.invalidate()
        let action = completion
        completion = nil
        action?()
    }
    override func accessibilityActivate() -> Bool {
        guard completion != nil else { return false }
        advance()
        return true
    }
}
