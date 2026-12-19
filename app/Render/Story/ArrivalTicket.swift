import UIKit

/// A reserved, noninteractive ticket in the same rail as Pause and Hurry.
/// Build every label at entry, then move only the ink and bus for a new step.
final class ArrivalTicket: UIView {
    private var journey = ArrivalFeedback()
    private var mode = ArrivalFeedback.Mode.hidden
    private var lastStep = 0
    private var still = false
    var progress: CGFloat { CGFloat(lastStep) / CGFloat(ArrivalFeedback.steps) }
    var isArriving: Bool { mode == .arriving }
    private let happy = UILabel()
    private let stretch = UILabel()
    private let approaching = UILabel()
    private let interrupted = UILabel()
    private let road = UIView()
    private let fill = UIView()
    private let bus = UIImageView(image: UIImage(systemName: "bus.fill"))
    private let stop = UIImageView(image: UIImage(systemName: "octagon.fill"))

    override init(frame: CGRect) {
        super.init(frame: frame)
        accessibilityIdentifier = "journey.arrival"
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        isUserInteractionEnabled = false
        isHidden = true
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.borderWidth = 1.5
        layer.borderColor = Art.gold.cgColor
        backgroundColor = RideCard.ink
        happy.text = "Everyone's happy!"
        stretch.text = "One more stretch to go."
        approaching.text = "Arriving…"
        interrupted.text = "Find happy seats"
        for label in [happy, stretch, approaching, interrupted] {
            label.textAlignment = .center
            label.textColor = label === happy ? Art.gold : Art.ivory
            label.font = .systemFont(ofSize: label === happy ? 16 : 14, weight: .bold)
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.62
            label.isHidden = true
            addSubview(label)
        }
        road.backgroundColor = Art.ivory.withAlphaComponent(0.30)
        fill.backgroundColor = Art.gold
        bus.tintColor = Art.gold
        stop.tintColor = Art.coral
        bus.contentMode = .scaleAspectFit
        stop.contentMode = .scaleAspectFit
        for piece in [road, fill, bus, stop] {
            piece.layer.cornerRadius = 2
            piece.isHidden = true
            addSubview(piece)
        }
    }

    required init?(coder: NSCoder) { nil }

    func place(in window: PlayWindow) {
        let rail = window.top
        let width = max(1, min(396, rail.width - 216))
        let box = CGRect(x: rail.maxX - width - 146, y: rail.minY + 3, width: width, height: 48)
        guard frame != box else { return }
        frame = box
        for label in [happy, stretch, approaching, interrupted] {
            label.frame = CGRect(x: 7, y: 0, width: width - 14, height: 22)
            label.layoutIfNeeded()
        }
        arrange()
    }

    private func arrange() {
        let w = bounds.width
        guard w > 0 else { return }
        let compact = w < 285
        let arriving = mode == .arriving || mode == .draining
        let pair = mode == .stretch || mode == .arriving
        let split = compact && pair
        let first = mode == .arriving && !compact ? w * 0.64 : w * 0.47
        let start: CGFloat = arriving ? 1 : 3
        happy.frame = CGRect(
            x: 6, y: split ? start : 0, width: pair && !compact ? first - 6 : w - 12,
            height: split ? (arriving ? 17 : 22) : (arriving ? 29 : 48))
        stretch.frame = CGRect(
            x: compact ? 6 : first, y: compact ? 23 : 0, width: compact ? w - 12 : w - first - 6,
            height: compact ? 22 : 48)
        approaching.frame = CGRect(
            x: compact ? 6 : first, y: compact ? 18 : 0, width: compact ? w - 12 : w - first - 6,
            height: compact ? 16 : 29)
        interrupted.frame = CGRect(x: 6, y: 0, width: w - 12, height: 29)
        let y: CGFloat = compact ? 38 : 34
        road.frame = CGRect(x: 15, y: y, width: w - 30, height: 4)
        stop.frame = CGRect(x: w - 22, y: y - 5, width: 14, height: 14)
        advance()
    }

    private func advance() {
        fill.frame = CGRect(
            x: road.frame.minX, y: road.frame.minY, width: road.frame.width * progress, height: 4)
        // The bus slows down near the sign. The fill itself stays linear.
        let eased = 1 - (1 - progress) * (1 - progress)
        let x = 15 + max(0, road.frame.width - 18) * (still ? 0 : eased)
        bus.frame = CGRect(x: x - 8, y: road.frame.midY - 8, width: 16, height: 16)
    }

    func reset() {
        journey = ArrivalFeedback()
        mode = .hidden
        lastStep = 0
        if !isHidden { isHidden = true }
    }

    func show(_ room: State, settled: Int, reduced: Bool, guided: Bool) {
        let next = journey.observe(room, settled: settled)
        guard mode != next.mode || lastStep != next.step || still != reduced else { return }
        still = reduced
        lastStep = next.step
        guard mode != next.mode else {
            if !isHidden { advance() }
            return
        }
        mode = next.mode
        isHidden = mode == .hidden
        guard !isHidden else { return }
        happy.isHidden = mode == .draining
        interrupted.isHidden = mode != .draining
        stretch.isHidden = mode != .stretch
        approaching.isHidden = !isArriving
        let progressVisible = isArriving || mode == .draining
        for piece in [road, fill, bus, stop] { piece.isHidden = !progressVisible }
        arrange()
        switch mode {
        case .hidden: break
        case .happy: accessibilityLabel = happy.text
        case .stretch: accessibilityLabel = "Everyone's happy! One more stretch to go."
        case .arriving: accessibilityLabel = "Everyone's happy! Arriving…"
        case .draining: accessibilityLabel = interrupted.text
        }
        if !guided && (next.cheer || isArriving) && UIAccessibility.isVoiceOverRunning {
            let message = next.cheer ? accessibilityLabel : approaching.text
            UIAccessibility.post(notification: .announcement, argument: message)
        }
    }
}
