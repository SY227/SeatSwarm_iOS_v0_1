import UIKit

/// A ticket is a single control. Neither text nor a hidden meter is overlaid on live play.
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

/// All text lives on the travel cards outside the live playing surface.
final class RideCard: UIView {
    static let ink = UIColor(red: 0.045, green: 0.21, blue: 0.23, alpha: 1)
    private let panel = UIView()
    private let stack = UIStackView()
    private let banner: Bool
    private var timer: Timer?
    private var elapsed: TimeInterval = 0
    private var last: TimeInterval?
    private var completion: (() -> Void)?
    init(frame: CGRect, banner: Bool = false) {
        self.banner = banner
        super.init(frame: frame)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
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
    override func layoutSubviews() {
        super.layoutSubviews()
        let safe = bounds.inset(by: safeAreaInsets)
        let w = max(150, min(banner ? 438 : 385, safe.width - (banner ? 142 : 32)))
        let inset: CGFloat = banner ? 8 : 17
        let h =
            stack.systemLayoutSizeFitting(
                CGSize(width: w - inset * 2, height: 0),
                withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
            ).height + inset * 2
        panel.frame = CGRect(
            x: safe.midX - w / 2, y: banner ? safe.minY + 6 : safe.midY - h / 2, width: w, height: h)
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
    func action(_ text: String, _ sym: String, primary: Bool = false, work: @escaping () -> Void) {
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
    }
    func goal(_ title: String, _ beat: String) {
        line(title, size: 18)
        line(beat, size: 14, detail: true)
        let symbols = UIStackView()
        symbols.distribution = .equalCentering
        symbols.isAccessibilityElement = true
        symbols.accessibilityLabel = "Swap seats to make everyone comfortable"
        for name in ["face.dashed", "arrow.right", "face.smiling.fill"] {
            let icon = UIImageView(image: UIImage(systemName: name))
            icon.tintColor = name == "face.dashed" ? .systemPurple : Art.teal
            icon.contentMode = .scaleAspectFit
            symbols.addArrangedSubview(icon)
        }
        let wrap = UIView()
        symbols.frame = CGRect(x: 0, y: 1, width: 85, height: 18)
        symbols.center.x = wrap.bounds.midX
        symbols.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin]
        wrap.addSubview(symbols)
        wrap.heightAnchor.constraint(equalToConstant: 20).isActive = true
        stack.addArrangedSubview(wrap)
    }
    func lanterns(_ count: Int) {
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
