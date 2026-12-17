import UIKit

/// The full-journey ticket exists between stops. It has no reference to the game or its save.
final class JourneyTicket: UIView {
    private let harbor = UIImageView()
    private let stamp = UIImageView()
    private let route = UILabel()
    private let seam = CAShapeLayer()
    private let scroll = UIScrollView()
    private let heading = UILabel()
    private let detail = UILabel()
    private let purchase = TicketButton()
    private let restoreButton = TicketButton()
    private let map = TicketButton()

    init(
        price: String?, buy: @escaping () -> Void, restore: @escaping () -> Void, back: @escaping () -> Void
    ) {
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = 22
        layer.cornerCurve = .continuous
        harbor.image = artwork("Stop0", "jpg", "Story")
        harbor.contentMode = .scaleAspectFill
        harbor.clipsToBounds = true
        stamp.image = artwork("Ticket", "png", "Props")
        stamp.contentMode = .scaleAspectFit
        stamp.layer.shadowOpacity = 0.3
        stamp.layer.shadowRadius = 4
        stamp.layer.shadowOffset = CGSize(width: 0, height: 3)
        route.text = "STOPS    09   →   48"
        route.backgroundColor = RideCard.ink
        route.textColor = Art.ivory
        route.textAlignment = .center
        route.font = .monospacedSystemFont(ofSize: 13, weight: .bold)
        route.isAccessibilityElement = false
        addSubview(harbor)
        addSubview(route)
        addSubview(stamp)
        seam.strokeColor = Art.teal.withAlphaComponent(0.5).cgColor
        seam.lineDashPattern = [3, 4]
        seam.lineWidth = 1.5
        layer.addSublayer(seam)
        addSubview(scroll)
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.canCancelContentTouches = true
        heading.text = "The full journey"
        heading.textColor = RideCard.ink
        heading.accessibilityTraits.insert(.header)
        detail.text = "Unlock the remaining 40 stops with one purchase. Your lanterns stay with you."
        detail.textColor = Art.teal
        for label in [heading, detail] {
            label.numberOfLines = 0
            label.isAccessibilityElement = true
            scroll.addSubview(label)
        }
        purchase.backgroundColor = Art.gold
        purchase.install("journey.buy", RideCard.ink, buy)
        setPrice(price)
        restoreButton.backgroundColor = RideCard.ink
        restoreButton.install("journey.restore", Art.ivory, restore)
        restoreButton.title("Restore purchases")
        map.layer.borderColor = Art.teal.cgColor
        map.layer.borderWidth = 1.5
        map.install("journey.back", RideCard.ink, back)
        map.title("Back to map")
        scroll.addSubview(purchase)
        scroll.addSubview(restoreButton)
        scroll.addSubview(map)
    }

    required init?(coder: NSCoder) { nil }

    private func artwork(_ name: String, _ ext: String, _ folder: String) -> UIImage? {
        let path = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Assets/" + folder)
        return path.flatMap { UIImage(contentsOfFile: $0.path) }
    }

    func setPrice(_ price: String?) {
        purchase.title(price.map { "Unlock for " + $0 } ?? "Unlock full journey")
    }

    private func font(_ base: UIFont, _ style: UIFont.TextStyle) -> UIFont {
        UIFontMetrics(forTextStyle: style).scaledFont(for: base, compatibleWith: traitCollection)
    }

    /// At accessibility sizes the decorative stub folds away and text gets the full card width.
    func arrange(in safe: CGRect, panel: UIView) {
        let width = max(1, min(safe.width - 36, 724))
        let accessibilitySize = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        let stub: CGFloat = width >= 570 && !accessibilitySize ? floor(width * 0.33) : 0
        let margin: CGFloat = 22
        let column = max(1, width - stub - 2 * margin)
        let serif = UIFont.systemFont(ofSize: 29, weight: .bold)
        let descriptor = serif.fontDescriptor.withDesign(.serif) ?? serif.fontDescriptor
        heading.font = font(UIFont(descriptor: descriptor, size: 29), .title1)
        detail.font = font(.systemFont(ofSize: 16, weight: .medium), .body)
        let limit = CGSize(width: column, height: CGFloat.greatestFiniteMagnitude)
        var y: CGFloat = 0
        for label in [heading, detail] {
            let h = ceil(label.sizeThatFits(limit).height)
            label.frame = CGRect(x: 0, y: y, width: column, height: h)
            y += h + (label === heading ? 5 : 16)
        }
        for button in [purchase, restoreButton, map] {
            let face = font(.systemFont(ofSize: 17, weight: .semibold), .headline)
            let h = button.arrange(at: y, width: column, font: face)
            y += h + (button === map ? 0 : 9)
        }
        let height = max(1, min(y + 2 * margin, safe.height - 24))
        panel.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        panel.center = CGPoint(x: safe.midX, y: safe.midY)
        frame = panel.bounds
        let viewport = max(1, height - 2 * margin)
        scroll.frame = CGRect(x: stub + margin, y: margin, width: column, height: viewport)
        scroll.contentSize = CGSize(width: column, height: y)
        scroll.isScrollEnabled = y > viewport
        scroll.contentOffset.y = max(0, min(scroll.contentOffset.y, y - viewport))
        harbor.isHidden = stub == 0
        stamp.isHidden = stub == 0
        route.isHidden = stub == 0
        seam.isHidden = stub == 0
        guard stub > 0 else { return }
        harbor.frame = CGRect(x: 0, y: 0, width: stub - 11, height: height - 42)
        route.frame = CGRect(x: 0, y: height - 42, width: stub - 11, height: 42)
        stamp.frame = CGRect(x: 10, y: 13, width: 86, height: 54)
        let line = UIBezierPath()
        line.move(to: CGPoint(x: stub, y: 6))
        line.addLine(to: CGPoint(x: stub, y: height - 6))
        seam.path = line.cgPath
    }
}

private final class TicketButton: UIButton {
    private let caption = UILabel()

    func install(_ id: String, _ color: UIColor, _ work: @escaping () -> Void) {
        accessibilityIdentifier = id
        accessibilityTraits = .button
        isAccessibilityElement = true
        caption.textAlignment = .center
        caption.numberOfLines = 0
        caption.textColor = color
        caption.isAccessibilityElement = false
        caption.isUserInteractionEnabled = false
        addSubview(caption)
        addAction(UIAction { _ in work() }, for: .touchUpInside)
    }

    func title(_ text: String) {
        caption.text = text
        accessibilityLabel = text
    }

    func arrange(at y: CGFloat, width: CGFloat, font: UIFont) -> CGFloat {
        caption.font = font
        let size = CGSize(width: max(1, width - 28), height: CGFloat.greatestFiniteMagnitude)
        let height = max(46, ceil(caption.sizeThatFits(size).height) + 22)
        frame = CGRect(x: 0, y: y, width: width, height: height)
        caption.frame = bounds.insetBy(dx: 14, dy: 10)
        layer.cornerRadius = min(24, height / 2)
        return height
    }

    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.72 : 1 } }
}
