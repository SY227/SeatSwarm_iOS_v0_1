import UIKit

/// A separate departure board. Dismiss it completely before starting a room.
final class CommuterMenu: UIViewController {
    private weak var ride: RideController?
    private let board = UIScrollView()
    private let route = UISegmentedControl(items: ["Rush Commuter", "Venue Remix"])
    private let close = UIButton(type: .system)
    private let tip = UILabel()
    private let ink = UIColor(red: 0.025, green: 0.145, blue: 0.194, alpha: 1)
    private let paper = UIColor(red: 1, green: 0.963, blue: 0.84, alpha: 1)
    private let honey = UIColor(red: 1, green: 0.77, blue: 0.33, alpha: 1)
    private var remix: Bool { route.selectedSegmentIndex == 1 }
    private var tickets: [UIButton] = []
    private var landscapes: [UIImageView] = []

    static func present(from host: RideController) {
        guard host.presentedViewController == nil else { return }
        host.present(departures(from: host), animated: true)
    }

    static func departures(from host: RideController) -> CommuterMenu {
        let menu = CommuterMenu()
        menu.ride = host
        menu.modalPresentationStyle = .fullScreen
        return menu
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ink
        let picture = UIImageView(image: Art.painting("concert", "Assets/Venues", "jpg"))
        picture.frame = view.bounds
        picture.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        picture.contentMode = .scaleAspectFill
        picture.clipsToBounds = true
        picture.alpha = 0.26
        view.addSubview(picture)
        route.selectedSegmentIndex = 0
        route.backgroundColor = .black.withAlphaComponent(0.3)
        route.selectedSegmentTintColor = honey
        route.setTitleTextAttributes([.foregroundColor: paper], for: .normal)
        route.setTitleTextAttributes([.foregroundColor: ink], for: .selected)
        route.addAction(UIAction { [weak self] _ in self?.refresh() }, for: .valueChanged)
        close.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        close.tintColor = paper
        close.accessibilityLabel = "Back to menu"
        close.addAction(UIAction { [weak self] _ in self?.dismiss(animated: true) }, for: .touchUpInside)
        view.addSubview(route)
        view.addSubview(close)
        view.addSubview(board)
        board.contentInsetAdjustmentBehavior = .never
        tip.numberOfLines = 0
        tip.font = .preferredFont(forTextStyle: .subheadline)
        tip.adjustsFontForContentSizeCategory = true
        tip.textAlignment = .center
        tip.textColor = paper
        board.addSubview(tip)
        for venue in Venue.allCases {
            let ticket = UIButton(type: .custom)
            ticket.layer.cornerRadius = 16
            ticket.clipsToBounds = true
            ticket.backgroundColor = paper
            ticket.accessibilityIdentifier = "commuter." + venue.rawValue
            ticket.addAction(UIAction { [weak self] _ in self?.play(venue) }, for: .touchUpInside)
            let painting = Art.painting(venue.rawValue, "Assets/Venues", "jpg")
            let size = CGSize(width: 740, height: 352)
            let landscape = UIImageView(image: painting.preparingThumbnail(of: size) ?? painting)
            landscape.isUserInteractionEnabled = false
            landscape.isAccessibilityElement = false
            landscape.contentMode = .scaleAspectFill
            landscape.clipsToBounds = true
            ticket.addSubview(landscape)
            landscapes.append(landscape)
            board.addSubview(ticket)
            tickets.append(ticket)
        }
        refresh()
    }

    private func play(_ venue: Venue) {
        guard let ride, ride.canPlay(venue), !isBeingDismissed else { return }
        let selectedRemix = remix
        dismiss(animated: true) { [weak ride] in
            if selectedRemix {
                ride?.startRemix(venue)
            } else {
                ride?.startRush(venue)
            }
        }
    }

    private func refresh() {
        guard let ride else { return }
        tip.text =
            remix
            ? "Choose a twist. Campaign stops stay as you left them."
            : "Keep everyone happy. Link three riders for extra time."
        for (venueIndex, venue) in Venue.allCases.enumerated() {
            let ticket = tickets[venueIndex]
            let rule = VenueRemix(venue)
            let name = venue == .cafe ? "Café" : venue.rawValue.capitalized
            let allowed = ride.canPlay(venue)
            let best = ride.bestWave(in: venue)
            let status = best > 0 ? "Best wave · \(best)" : "Start your first wave"
            let lock = venue == .bus ? "Clear stop 8 to play free" : "Included in Full Journey"
            let action = remix ? rule.instruction : status
            let title = remix ? name + " · " + rule.title : name
            var config = UIButton.Configuration.plain()
            config.title = title
            config.subtitle = allowed ? action : lock
            let icon: String
            switch venue {
            case .bus: icon = "bus.fill"
            case .cafe: icon = "cup.and.saucer.fill"
            case .theater: icon = "film.fill"
            case .wedding: icon = "heart.fill"
            case .ferry: icon = "ferry.fill"
            case .concert: icon = "music.note"
            }
            config.image = UIImage(systemName: allowed ? icon : "lock.fill")
            config.imagePlacement = .trailing
            config.imagePadding = 8
            config.titleAlignment = .leading
            config.titlePadding = 4
            config.titleLineBreakMode = .byWordWrapping
            config.subtitleLineBreakMode = .byWordWrapping
            config.baseForegroundColor = ink
            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 14, bottom: 12, trailing: 14)
            let color = ink
            let headline = UIFont.preferredFont(forTextStyle: .headline)
            let detail = UIFont.preferredFont(forTextStyle: .subheadline)
            config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var result = attributes
                result.font = headline
                result.foregroundColor = color
                return result
            }
            config.subtitleTextAttributesTransformer = UIConfigurationTextAttributesTransformer {
                attributes in
                var result = attributes
                result.font = detail
                result.foregroundColor = color
                return result
            }
            ticket.configuration = config
            ticket.contentHorizontalAlignment = .fill
            ticket.isEnabled = allowed
            ticket.accessibilityLabel = title
            ticket.accessibilityValue = allowed ? action : lock
            ticket.backgroundColor = allowed ? paper : paper.withAlphaComponent(0.75)
            ticket.layer.borderWidth = allowed ? 2 : 0
            landscapes[venueIndex].alpha = allowed ? 1 : 0.55
            ticket.layer.borderColor = (remix ? honey : UIColor.systemTeal).cgColor
        }
        board.contentOffset = .zero
        view.setNeedsLayout()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safe = view.safeAreaLayoutGuide.layoutFrame.insetBy(dx: 12, dy: 4)
        let span = min(1040, safe.width)
        let w = min(404, span - 52)
        route.frame = CGRect(x: safe.midX - w / 2 - 26, y: safe.minY, width: w, height: 44)
        close.frame = CGRect(x: route.frame.maxX + 8, y: safe.minY, width: 44, height: 44)
        board.frame = CGRect(
            x: safe.midX - span / 2, y: safe.minY + 48, width: span, height: safe.height - 48)
        let gap: CGFloat = 12
        let columns =
            traitCollection.preferredContentSizeCategory.isAccessibilityCategory
            ? 1 : (span >= 696 ? 3 : (span >= 462 ? 2 : 1))
        let width = (span + gap) / CGFloat(columns) - gap
        let box = CGSize(width: width, height: .greatestFiniteMagnitude)
        let header = tip.sizeThatFits(CGSize(width: span, height: .greatestFiniteMagnitude))
        tip.frame = CGRect(x: 0, y: 4, width: span, height: ceil(header.height))
        var y = tip.frame.maxY + gap
        let rows = CGFloat(tickets.count / columns)
        let available = board.bounds.height - y
        let minimum = min(298, (available / rows - gap).rounded(.down))
        let large = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        let side = !large && columns < 3 && width >= 290 ? floor(width * 0.25) : 0
        let banner = side == 0 && !large && minimum >= 116 ? min(184, floor(minimum * 0.41)) : 0
        y += max(0, (available - (minimum + gap) * rows) / 2)
        for ticket in tickets {
            guard var config = ticket.configuration else { continue }
            let inset = NSDirectionalEdgeInsets(
                top: 10 + banner, leading: 12 + side, bottom: 10, trailing: 12)
            if config.contentInsets != inset {
                config.contentInsets = inset
                ticket.configuration = config
            }
        }
        for start in stride(from: 0, to: tickets.count, by: columns) {
            let group = tickets[start..<(start + columns)]
            let measured = group.map { $0.sizeThatFits(box).height }.max() ?? 0
            let height = max(80, minimum, ceil(measured))
            for (offset, ticket) in group.enumerated() {
                ticket.frame = CGRect(x: CGFloat(offset) * (width + gap), y: y, width: width, height: height)
                let landscape = landscapes[start + offset]
                landscape.isHidden = banner == 0 && side == 0
                landscape.frame = CGRect(
                    x: 0, y: 0, width: side > 0 ? side : width, height: side > 0 ? height : banner)
            }
            y += height + gap
        }
        board.contentSize = CGSize(width: span, height: y)
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if isViewLoaded,
            previousTraitCollection?.preferredContentSizeCategory
                != traitCollection.preferredContentSizeCategory
        {
            refresh()
        }
    }
}
