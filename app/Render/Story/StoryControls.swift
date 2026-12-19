import UIKit

/// UIKit gives the map, menus and switches standard focus, VoiceOver and hit testing.
/// This entire view is detached before a playable room is presented.
final class StoryControls: UIView {
    var daily: (() -> Void)? {
        didSet {
            if page == .menu && !subviews.isEmpty { rebuild() }
        }
    }
    var commuter: (() -> Void)? {
        didSet {
            if page == .menu && !subviews.isEmpty { rebuild() }
        }
    }
    var select: ((FlowEvent) -> Void)?
    var requestReset: (() -> Void)?
    var unlock: (() -> Void)? { didSet { refreshStore() } }
    var restore: (() -> Void)? { didSet { refreshStore() } }
    var unlocked = false { didSet { refreshStore() } }

    private func refreshStore() {
        if page == .settings && !subviews.isEmpty { rebuild() }
    }
    private let page: AppScreen
    private let journey: Journey
    private let resumeStop: Int?
    private let stages: [StageDefinition]
    private var options: Preferences
    private var selected: Venue
    private var previousSize = CGSize.zero
    private var previousInsets = UIEdgeInsets.zero
    private let night = UIColor(red: 0.025, green: 0.145, blue: 0.194, alpha: 1)
    private let cream = UIColor(red: 1, green: 0.959, blue: 0.822, alpha: 1)
    private let honey = UIColor(red: 1, green: 0.77, blue: 0.33, alpha: 1)
    private let mint = UIColor(red: 0.48, green: 0.90, blue: 0.79, alpha: 1)
    private let names = [
        "Countryside bus", "Harborside café", "Movie theater", "Garden wedding", "Evening ferry",
        "Lantern concert",
    ]
    private let icons = ["bus.fill", "cup.and.saucer.fill", "film", "heart.fill", "ferry.fill", "music.note"]
    private var safe: CGRect { bounds.inset(by: safeAreaInsets) }
    private var unit: CGFloat { min(1.55, max(0.8, min(bounds.width / 844, safe.height / 370))) }

    init(
        frame: CGRect, page: AppScreen, journey: Journey, stages: [StageDefinition], focus: Int?,
        pausedStop: Int? = nil
    ) {
        self.page = page
        self.journey = journey
        resumeStop = journey.resumeStop(paused: pausedStop)
        self.stages = stages
        self.options = journey.preferences
        let id = focus ?? journey.current
        self.selected = stages.first { $0.id == id }?.venue ?? .bus
        super.init(frame: frame)
        backgroundColor = .clear
        accessibilityViewIsModal = true
    }
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        if previousSize == bounds.size && previousInsets == safeAreaInsets { return }
        previousSize = bounds.size
        previousInsets = safeAreaInsets
        rebuild()
    }

    private func rebuild() {
        subviews.forEach { $0.removeFromSuperview() }
        switch page {
        case .menu: menu()
        case .settings: settings()
        case .map: map()
        default: break
        }
    }

    private func font(_ size: CGFloat, _ weight: UIFont.Weight, serif: Bool = false) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let face = base.fontDescriptor.withDesign(serif ? .serif : .rounded) else { return base }
        return UIFont(descriptor: face, size: size)
    }
    private func label(
        _ title: String, _ rect: CGRect, _ points: CGFloat, _ weight: UIFont.Weight, _ color: UIColor,
        serif: Bool = false, align: NSTextAlignment = .center
    ) {
        let line = UILabel(frame: rect)
        line.text = title
        line.font = font(points, weight, serif: serif)
        line.textAlignment = align
        line.textColor = color
        line.adjustsFontSizeToFitWidth = true
        line.minimumScaleFactor = 0.55
        line.shadowColor = night.withAlphaComponent(0.88)
        line.shadowOffset = CGSize(width: 0, height: max(1, points * 0.04))
        addSubview(line)
    }

    private func fade(_ rect: CGRect, _ colors: [UIColor], horizontal: Bool = false) {
        let field = UIView(frame: rect)
        field.isUserInteractionEnabled = false
        let layer = CAGradientLayer()
        layer.frame = field.bounds
        layer.colors = colors.map { $0.cgColor }
        if horizontal {
            layer.startPoint = CGPoint(x: 0, y: 0.5)
            layer.endPoint = CGPoint(x: 1, y: 0.5)
        }
        field.layer.addSublayer(layer)
        addSubview(field)
    }

    private func button(
        _ rect: CGRect, _ title: String, _ symbol: String, _ color: UIColor,
        _ ink: UIColor, _ textSize: CGFloat, _ action: @escaping () -> Void
    ) -> UIButton {
        let key = UIButton(type: .custom)
        key.frame = rect
        var config = UIButton.Configuration.plain()
        config.title = title.isEmpty ? nil : title
        config.image =
            symbol.isEmpty
            ? nil
            : UIImage(
                systemName: symbol,
                withConfiguration: UIImage.SymbolConfiguration(pointSize: textSize * 0.92, weight: .bold))
        config.imagePadding = title.isEmpty ? 0 : 9 * unit
        config.contentInsets = .zero
        let face = font(textSize, .bold)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var result = attributes
            result.font = face
            return result
        }
        config.baseForegroundColor = ink
        key.configuration = config
        key.tintColor = ink
        key.backgroundColor = color
        key.layer.cornerRadius = rect.height / 2
        key.layer.borderWidth = 1.5 * unit
        key.layer.borderColor = cream.withAlphaComponent(color == honey ? 0.9 : 0.48).cgColor
        key.layer.shadowColor = UIColor.black.cgColor
        key.layer.shadowOffset = CGSize(width: 0, height: 3 * unit)
        key.layer.shadowRadius = 4 * unit
        key.layer.shadowOpacity = 0.32
        key.addAction(UIAction { _ in action() }, for: .touchUpInside)
        addSubview(key)
        return key
    }
    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        if page == .menu
            && previous?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory
        {
            previousSize = .zero
            setNeedsLayout()
        }
    }

    private func menu() {
        let u = unit
        let width = min(safe.width - 16, max(274 * u, min(bounds.width * 0.43, 345 * u)))
        let center = min(safe.midX, max(safe.minX + width / 2, bounds.width * 0.252))
        let x = center - width * 0.5
        let height = max(44, 51 * u)
        let gap = 9 * u
        let count: CGFloat = resumeStop == nil ? 2 : 3
        let group = count * height + (count - 1) * gap
        let y = min(safe.midY - 4 * u, safe.maxY - group - 8 * u)
        let titleTop = max(safe.minY + 3, y - 134 * u)
        let titleHeight = min(85 * u, y - titleTop - 38 * u)
        fade(
            bounds, [night.withAlphaComponent(0.48), night.withAlphaComponent(0.08), .clear], horizontal: true
        )
        label(
            "Seat Swarm", CGRect(x: x, y: titleTop, width: width, height: titleHeight), 70 * u, .black, honey,
            serif: true)
        label(
            "The Long Way to the Lantern Festival",
            CGRect(x: x, y: y - 39 * u, width: width, height: 26 * u), 15 * u, .medium, cream)
        let buttonWidth = min(width - 6 * u, (resumeStop == nil ? 237 : 285) * u)
        let row = CGRect(x: center - buttonWidth / 2, y: y, width: buttonWidth, height: height)
        func size(_ title: String, _ base: CGFloat) -> CGFloat {
            let requested = UIFontMetrics(forTextStyle: .headline).scaledValue(
                for: base * u, compatibleWith: traitCollection)
            let unitWidth = (title as NSString).size(withAttributes: [.font: font(20, .bold)]).width / 20
            // Reserve the symbol, inset and padding, even with accessibility sizes.
            return min(requested, height * 0.51, (buttonWidth - 29 * u) / (unitWidth + 1.3))
        }
        let play = resumeStop.map { "Continue · Stop \($0)" } ?? "Play"
        let primary = button(row, play, "play.fill", honey, night, size(play, 20)) { [weak self] in
            guard let self else { return }
            self.select?(self.resumeStop == nil ? .begin : .resume)
        }
        primary.accessibilityIdentifier = "journey.play"
        if resumeStop != nil {
            let start = "Start from Beginning"
            let reset = button(
                row.offsetBy(dx: 0, dy: height + gap), start, "arrow.counterclockwise",
                night.withAlphaComponent(0.91), cream, size(start, 18)
            ) { [weak self] in self?.requestReset?() }
            reset.accessibilityIdentifier = "journey.beginning"
        }
        let map = button(
            row.offsetBy(dx: 0, dy: (count - 1) * (height + gap)),
            "Journey map", "map.fill", night.withAlphaComponent(0.87), cream, size("Journey map", 18)
        ) { [weak self] in self?.select?(.journey) }
        map.accessibilityIdentifier = "journey.map"
        let diameter = max(44, 46 * u)
        if let daily {
            _ = button(
                CGRect(
                    x: safe.maxX - diameter - 179 * u, y: safe.minY + 14 * u,
                    width: 155 * u, height: diameter),
                BuildOptions.dailySeat ? "Daily Seat" : "Sticker album",
                BuildOptions.dailySeat ? "calendar" : "book", mint, night, 17 * u, daily)
        }
        if let commuter {
            let width = 167 * u + diameter
            let route = button(
                CGRect(
                    x: safe.maxX - width - 12 * u, y: safe.minY + 14 * u + diameter + 10 * u,
                    width: width, height: diameter),
                "Rush & Remix", "tram.fill", night.withAlphaComponent(0.91), cream, 17 * u, commuter)
            route.accessibilityIdentifier = "journey.commuter"
        }
        let gear = button(
            CGRect(
                x: safe.maxX - diameter - 12 * u, y: safe.minY + 14 * u, width: diameter, height: diameter),
            "", "gearshape.fill", night.withAlphaComponent(0.84), cream, 23 * u
        ) { [weak self] in self?.select?(.settings) }
        gear.accessibilityLabel = "Settings"
    }

    private func heading(_ name: String) {
        let u = unit
        let side = max(44, 46 * u)
        let start = safe.minX + 14 * u
        let top = safe.minY + 11 * u
        let key = button(
            CGRect(x: start, y: top, width: side, height: side), "", "chevron.left",
            night.withAlphaComponent(0.88), cream, 22 * u
        ) { [weak self] in self?.select?(.back) }
        key.accessibilityLabel = "Back"
        label(
            name, CGRect(x: start + side + 14 * u, y: top, width: 280 * u, height: side), 28 * u, .bold,
            cream, serif: true, align: .left)
    }

    private func settings() {
        let u = unit
        fade(
            bounds, [night, night.withAlphaComponent(0.83), night.withAlphaComponent(0.76)], horizontal: true)
        heading("Settings")
        let margin = min(36 * u, safe.width * 0.05)
        signChoices(right: safe.maxX - margin, scale: u)
        let width = (safe.width - 4 * margin) / 2
        let top = safe.minY + max(64, 72 * u)
        let row = min(58 * u, (safe.height - max(64, 72 * u) - max(98, 108 * u)) / 3)
        let rows: [(String, WritableKeyPath<Preferences, Bool>)] = [
            ("Sound", \.sound), ("Music", \.music), ("Haptics", \.haptics),
            ("Reduce Motion", \.reduced), ("Hints", \.hints), ("Relax · 30% slower", \.relax),
        ]
        for (index, entry) in rows.enumerated() {
            let left = safe.minX + margin + CGFloat(index / 3) * (width + 2 * margin)
            let y = top + CGFloat(index % 3) * row
            let key = entry.1
            label(
                entry.0, CGRect(x: left, y: y, width: width - 64, height: row), 21 * u, .semibold, cream,
                align: .left)
            let toggle = UISwitch()
            toggle.center = CGPoint(x: left + width - 27, y: y + row / 2)
            toggle.onTintColor = UIColor(red: 0.14, green: 0.64, blue: 0.53, alpha: 1)
            toggle.accessibilityLabel = entry.0
            toggle.isOn = options[keyPath: key]
            toggle.addAction(
                UIAction { [weak self, weak toggle] _ in
                    guard let self, let toggle else { return }
                    self.options[keyPath: key] = toggle.isOn
                    self.select?(.change(self.options))
                }, for: .valueChanged)
            addSubview(toggle)
            let rule = UIView(frame: CGRect(x: left, y: y + row - 1, width: width, height: 1))
            rule.backgroundColor = cream.withAlphaComponent(0.22)
            addSubview(rule)
        }
        let left = safe.minX + margin
        let buttons = top + row * 3 + 6 * u
        let rowHeight = max(34, 35 * u)
        if BuildOptions.dailySeat || BuildOptions.album {
            let toggle = UISwitch()
            toggle.isOn = DailyJournal.visible
            toggle.center = CGPoint(x: left + width - 27, y: buttons + rowHeight / 2)
            toggle.accessibilityLabel = "Daily Seat and album"
            toggle.addAction(
                UIAction { [weak toggle] _ in
                    DailyJournal.visible = toggle?.isOn ?? true
                }, for: .valueChanged)
            addSubview(toggle)
            label(
                "Daily Seat & album", CGRect(x: left, y: buttons, width: width - 62, height: rowHeight),
                18 * u, .semibold, cream, align: .left)
        }
        label(
            "Two fingers to undo · Pinch to zoom",
            CGRect(x: safe.maxX - margin - width, y: buttons, width: width, height: rowHeight),
            14 * u, .medium, cream, align: .left)
        let y = buttons + rowHeight + 2
        let height = max(44, 48 * u)
        if unlock != nil && !unlocked {
            _ = button(
                CGRect(x: left, y: y, width: width, height: height),
                "Unlock all stops", "lock.open.fill", honey, night, 17 * u
            ) { [weak self] in self?.unlock?() }
        }
        if unlocked && restore != nil {
            label(
                "Full journey purchased", CGRect(x: left, y: y, width: width, height: height), 17 * u, .bold,
                mint, align: .left)
        }
        if restore != nil {
            _ = button(
                CGRect(x: safe.maxX - margin - width, y: y, width: width, height: height),
                "Restore purchases", "arrow.clockwise", night, cream, 17 * u
            ) { [weak self] in self?.restore?() }
        }
    }

    private func signChoices(right: CGFloat, scale u: CGFloat) {
        let modes: [SignMode] = [.always, .unhappy, .tap]
        let control = UISegmentedControl(items: ["Always", "When unhappy", "On tap"])
        let width = min(safe.width * 0.54, max(316, 328 * u))
        let y = safe.minY + 11 * u
        let height = max(44, 46 * u)
        let x = right - width
        label(
            "Signs", CGRect(x: x - 66 * u, y: y, width: 54 * u, height: height), max(15, 17 * u),
            .bold, cream, align: .right)
        control.apportionsSegmentWidthsByContent = true
        control.frame = CGRect(x: x, y: y, width: width, height: height)
        control.backgroundColor = night
        control.selectedSegmentTintColor = honey
        let face = font(max(13, 14 * u), .bold)
        control.setTitleTextAttributes([.foregroundColor: cream, .font: face], for: .normal)
        control.setTitleTextAttributes([.foregroundColor: night, .font: face], for: .selected)
        control.accessibilityIdentifier = "journey.signs"
        control.accessibilityLabel = "Rider signs"
        control.selectedSegmentIndex = modes.firstIndex(of: options.signs) ?? 0
        control.addAction(
            UIAction { [weak self, weak control] _ in
                guard let self, let index = control?.selectedSegmentIndex, modes.indices.contains(index)
                else { return }
                self.options.signs = modes[index]
                self.select?(.change(self.options))
            }, for: .valueChanged)
        addSubview(control)
    }

    private func goal() {
        let u = unit
        let count = journey.totalLanterns
        let met = count >= Journey.lanternGoal
        let finished = !stages.isEmpty && journey.completed == stages.count
        let width = min(277 * u, safe.width * 0.39)
        let rect = CGRect(
            x: safe.minX + safe.width * 0.76 - width, y: safe.minY + 11 * u,
            width: width, height: max(44, 46 * u))
        let total = "\(count) / \(Journey.campaignLength * 3)"
        let target = met ? "Lantern Night" : "Goal \(Journey.lanternGoal)"
        let key = button(
            rect, total + "  ·  " + target, finished ? "play.fill" : "sparkles",
            night.withAlphaComponent(0.88), met ? mint : honey, 16 * u
        ) { [weak self] in self?.select?(.watchEnding) }
        key.accessibilityLabel = "\(count) lanterns. Collect 100 for Lantern Night."
        if finished {
            key.accessibilityHint = "Watch the ending"
        } else {
            key.accessibilityTraits = .staticText
            key.isUserInteractionEnabled = false
        }
    }

    private func map() {
        let u = unit
        let w = bounds.width, h = bounds.height
        let venues = Venue.allCases
        let rail = safe.maxY - max(52, 62 * u) - 4 * u
        let anchors: [(CGFloat, CGFloat)] = [
            (0.142, 0.524), (0.366, 0.477), (0.514, 0.296), (0.602, 0.51), (0.779, 0.60), (0.857, 0.171),
        ]
        let painting = Postcard.artFrame(bounds.size)
        let points = anchors.map { CGPoint(x: $0.0 * w, y: painting.minY + $0.1 * painting.height) }
        fade(CGRect(x: 0, y: 0, width: w, height: 112 * u), [night.withAlphaComponent(0.74), .clear])
        fade(
            CGRect(x: 0, y: rail - 80 * u, width: w, height: h - rail + 80 * u),
            [.clear, night.withAlphaComponent(0.91), night, night])
        let field = UIView(frame: bounds)
        field.isUserInteractionEnabled = false
        let path = UIBezierPath()
        path.move(to: points[0])
        for (a, b) in zip(points, points.dropFirst()) {
            let bend: CGFloat = a.y < b.y ? 1 : -1
            path.addCurve(
                to: b, controlPoint1: CGPoint(x: a.x + (b.x - a.x) * 0.39, y: a.y + bend * 56 * u),
                controlPoint2: CGPoint(x: b.x - (b.x - a.x) * 0.34, y: b.y - bend * 46 * u))
        }
        for (width, color) in [(7.0, night.withAlphaComponent(0.72)), (3.5, cream)] {
            let line = CAShapeLayer()
            line.path = path.cgPath
            line.fillColor = nil
            line.strokeColor = color.cgColor
            line.lineDashPattern = [NSNumber(value: Double(3 * u)), NSNumber(value: Double(10 * u))]
            line.lineCap = .round
            line.lineWidth = CGFloat(width) * u
            field.layer.addSublayer(line)
        }
        addSubview(field)
        heading("Journey map")
        goal()
        for (i, v) in venues.enumerated() {
            let stops = stages.filter { $0.venue == v }
            let earned = stops.reduce(0) { $0 + journey.lanterns(for: $1.id) }
            let chosen = selected == v
            let unlocked = stops.contains { journey.unlocked($0.id) }
            let mark = points[i]
            let diameter = max(44, (chosen ? 60 : 47) * u)
            let key = button(
                CGRect(x: mark.x - diameter / 2, y: mark.y - diameter / 2, width: diameter, height: diameter),
                "", icons[i], chosen ? honey : night.withAlphaComponent(0.93),
                chosen ? night : (unlocked ? mint : cream.withAlphaComponent(0.70)), chosen ? 27 * u : 22 * u
            ) { [weak self] in
                self?.selected = v
                self?.rebuild()
            }
            key.accessibilityLabel = names[i] + (unlocked ? ", \(earned) lanterns" : ", locked")
            key.isEnabled = !stops.isEmpty
            if chosen { key.accessibilityTraits.insert(.selected) }
            key.layer.borderWidth = (chosen ? 3 : 2) * u
            if !stops.isEmpty && stops.allSatisfy({ journey.lanterns(for: $0.id) > 0 }) {
                let badge = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
                badge.tintColor = mint
                badge.backgroundColor = night
                badge.layer.cornerRadius = 9 * u
                badge.frame = CGRect(
                    x: diameter - 14 * u, y: diameter - 15 * u, width: 18 * u, height: 18 * u)
                key.addSubview(badge)
            }
        }
        let index = venues.firstIndex(of: selected) ?? 0
        let options = stages.filter { $0.venue == selected }
        let span = min(safe.width - 16 * u, 630 * u)
        let startX = safe.midX - span / 2
        let earned = options.reduce(0) { $0 + journey.lanterns(for: $1.id) }
        let title = names[index] + "   ·   \(earned) / \(options.count * 3)"
        let showGoals = BuildOptions.story && safe.width > 470
        label(
            title,
            CGRect(
                x: startX, y: rail - 42 * u, width: span * (showGoals ? 0.56 : 1),
                height: 38 * u), 22 * u, .bold, cream, serif: true)
        if BuildOptions.story {
            let caption = StoryLedger.summary(in: selected, lanterns: earned)
            let frame = CGRect(
                x: startX + span * 0.57, y: showGoals ? rail - 47 : rail - 92,
                width: span * 0.43, height: 44)
            _ = button(frame, caption, "envelope.fill", night.withAlphaComponent(0.91), mint, 14 * u) {
                [weak self] in
                guard let self else { return }
                StoryLedger.showGoals(
                    in: self.selected, lanterns: earned, from: self.window?.rootViewController)
            }
        }
        let slot = span / CGFloat(max(1, options.count))
        for (i, stage) in options.enumerated() {
            let x = startX + (CGFloat(i) + 0.5) * slot
            let earned = journey.lanterns(for: stage.id)
            let complete = earned > 0
            let available = journey.unlocked(stage.id)
            let id = stage.id
            let radius = max(44, 48 * u)
            let key = button(
                CGRect(x: x - radius / 2, y: rail + 6 * u, width: radius, height: radius), "",
                available ? "" : "lock.fill", available ? (complete ? night : honey) : night,
                cream.withAlphaComponent(0.5), 16 * u
            ) { [weak self] in self?.select?(.play(id)) }
            let detail = complete ? ", \(earned) of 3 lanterns" : ""
            key.accessibilityLabel = "\(id). \(stage.title)" + (available ? detail : ", locked")
            key.isEnabled = available
            key.alpha = available ? 1 : 0.88
            if !available {
                var design = key.configuration
                design?.image = UIImage(
                    systemName: "lock.fill",
                    withConfiguration: UIImage.SymbolConfiguration(pointSize: 15 * u, weight: .semibold))?
                    .withTintColor(cream.withAlphaComponent(0.84), renderingMode: .alwaysOriginal)
                key.configuration = design
            }
            if complete {
                let lamp = UIImage(named: "Assets/Props/Lantern.png")
                for offset in 0..<3 {
                    let token = UIImageView(image: lamp)
                    let x = radius * (0.18 + CGFloat(offset) * 0.22)
                    token.frame = CGRect(x: x, y: radius * 0.52, width: radius * 0.2, height: radius * 0.31)
                    token.contentMode = .scaleAspectFit
                    token.alpha = offset < earned ? 1 : 0.22
                    key.addSubview(token)
                }
            }
            if available {
                let number = UILabel(frame: key.bounds)
                if complete { number.center.y = radius * 0.32 }
                number.textAlignment = .center
                number.textColor = complete ? cream : night
                number.text = String(id)
                number.font = font((complete ? 15 : 21) * u, .heavy)
                if complete {
                    number.shadowColor = night
                    number.shadowOffset = CGSize(width: 1, height: 1)
                }
                key.addSubview(number)
            }
        }
    }
}

#if targetEnvironment(simulator)
    extension StoryControls {
        /// Run the real menu layout for the current device and a compact landscape phone.
        func verifySavedMenu() -> Bool {
            func fits(_ page: StoryControls) -> Bool {
                let keys = page.subviews.compactMap { $0 as? UIButton }
                let titles = keys.compactMap { $0.configuration?.title }
                guard let stop = page.resumeStop,
                    titles.prefix(3).elementsEqual([
                        "Continue · Stop \(stop)", "Start from Beginning", "Journey map",
                    ])
                else { return false }
                for (i, key) in keys.enumerated() {
                    guard key.frame.width >= 44, key.frame.height >= 44,
                        page.safe.contains(key.frame),
                        !keys.prefix(i).contains(where: { $0.frame.intersects(key.frame) })
                    else { return false }
                }
                return true
            }
            let host = UIViewController()
            let child = UIViewController()
            host.addChild(child)
            let traits = UITraitCollection(preferredContentSizeCategory: .accessibilityExtraExtraExtraLarge)
            host.setOverrideTraitCollection(traits, forChild: child)
            let compact = StoryControls(
                frame: CGRect(x: 0, y: 0, width: 667, height: 375),
                page: .menu, journey: journey, stages: stages, focus: nil, pausedStop: resumeStop)
            child.view = compact
            host.view.addSubview(compact)
            child.didMove(toParent: host)
            compact.daily = {}
            compact.commuter = {}
            compact.setNeedsLayout()
            compact.layoutIfNeeded()
            return fits(self) && fits(compact)
        }
    }
#endif
