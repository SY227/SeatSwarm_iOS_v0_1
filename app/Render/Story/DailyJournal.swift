import UIKit

/// The album persists independently of the journey, paid entitlement and room checkpoint.
/// Store a description of the moment so rendering a postcard never stalls a move.
private struct StickerAlbum: Codable {
    struct Moment: Codable {
        let rider: Species
        let venue: Venue
        let stop: String
        let seat: Int
    }
    struct Sticker: Codable {
        let name: String
        let icon: Data
    }
    var moments = [Moment]()
    var postcards = [Venue]()
    var stickers = [String: Sticker]()
    static let key = "seatSwarm.album.v1"
    static func read() -> Self {
        guard let bytes = UserDefaults.standard.data(forKey: key),
            let book = try? PropertyListDecoder().decode(Self.self, from: bytes)
        else { return Self() }
        return book
    }

    mutating func collect(_ room: State) {
        let venue = room.stage.venue
        var changed = false
        if !postcards.contains(venue) {
            postcards.append(venue)
            changed = true
        }
        for rider in room.stage.cast {
            guard let seat = room.seating.seat(of: rider), room.concern(rider) == nil else { continue }
            if !moments.contains(where: { $0.rider == rider }) {
                moments.append(Moment(rider: rider, venue: venue, stop: room.stage.title, seat: seat.raw + 1))
                changed = true
            }
            for rule in room.rules(rider) {
                let key = String(String(describing: rule.preference).prefix { $0 != "(" })
                guard stickers[key] == nil else { continue }
                let glyph = RuleGlyph(rule.preference)
                guard let image = RuleArt.icon(glyph).pngData() else { continue }
                stickers[key] = Sticker(name: glyph.phrase(in: venue), icon: image)
                changed = true
            }
        }
        if changed, let bytes = try? PropertyListEncoder().encode(self) {
            UserDefaults.standard.set(bytes, forKey: Self.key)
        }
    }
}

@MainActor
final class DailyJournal {
    private let policy = EngagementPolicy(dailySeat: ProcessInfo.processInfo.arguments.contains("-dailySeat"))
    var enabled: Bool { policy.dailySeat }
    private lazy var album = StickerAlbum.read()
    private var previous: State?
    private var selected = ""

    func observe(_ room: State) {
        guard enabled else { return }
        if let old = previous, old.stage.fingerprint == room.stage.fingerprint,
            old.phase == room.phase, old.metrics.committed == room.metrics.committed,
            old.metrics.undos == room.metrics.undos, old.sun == room.sun, old.noisyRow == room.noisyRow,
            room.tick >= old.tick, !room.disruption
        {
            return
        }
        previous = room
        album.collect(room)
    }

    func present(from host: UIViewController, play: @escaping (StageDefinition) -> Void) {
        guard enabled, host.presentedViewController == nil else { return }
        let archive = DailyArchive(style: .insetGrouped)
        archive.album = album
        archive.play = { [weak self] date, stage in
            self?.selected = date
            play(stage)
        }
        let book = UINavigationController(rootViewController: archive)
        book.modalPresentationStyle = .formSheet
        host.present(book, animated: true)
    }

    func result(from host: UIViewController, stage: StageDefinition, room: State, then: @escaping () -> Void)
    {
        observe(room)
        let grid = Dictionary(grouping: stage.graph.ids) { stage.graph[$0].row }
        let pattern = grid.keys.sorted().map { row in
            (grid[row] ?? []).sorted { stage.graph[$0].column < stage.graph[$1].column }.map { id in
                room.seating.occupant(id) == nil ? "⬜️" : "🟩"
            }.joined()
        }.joined(separator: "\n")
        let receipt = "Daily Seat · \(selected)\n\(stage.venue.rawValue.capitalized)\n\(pattern)"
        let alert = UIAlertController(
            title: "Daily Seat", message: selected + "\n\n" + pattern,
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Done", style: .cancel) { _ in then() })
        alert.addAction(
            UIAlertAction(title: "Share seats", style: .default) { [weak host] _ in
                guard let host else { return }
                let share = UIActivityViewController(activityItems: [receipt], applicationActivities: nil)
                share.popoverPresentationController?.sourceView = host.view
                share.popoverPresentationController?.sourceRect = CGRect(
                    x: host.view.bounds.midX, y: host.view.bounds.midY, width: 1, height: 1)
                share.completionWithItemsHandler = { _, _, _, _ in then() }
                host.present(share, animated: true)
            })
        host.present(alert, animated: true)
    }
}

@MainActor
private final class DailyArchive: UITableViewController {
    // UTC midnight, 1 January 2026. A single captured day also fixes the sheet across midnight.
    private let epoch = Date(timeIntervalSince1970: 1_767_225_600)
    private lazy var today = max(0, Int(Date().timeIntervalSince(epoch) / 86_400))
    private let calendar = EngagementPolicy(dailySeat: true)
    private let pages = UISegmentedControl(items: ["Daily Seat", "Sticker album"])
    private var collecting: Bool { pages.selectedSegmentIndex == 1 }
    private let format: DateFormatter = {
        let display = DateFormatter()
        display.timeZone = TimeZone(secondsFromGMT: 0)
        display.dateStyle = .medium
        return display
    }()
    var album = StickerAlbum()
    var play: ((String, StageDefinition) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        pages.selectedSegmentIndex = 0
        pages.addAction(UIAction { [weak self] _ in self?.tableView.reloadData() }, for: .valueChanged)
        navigationItem.titleView = pages
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            systemItem: .done, primaryAction: UIAction { [weak self] _ in self?.dismiss(animated: true) })
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 68
    }

    override func numberOfSections(in tableView: UITableView) -> Int { collecting ? 3 : 2 }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if collecting { return [album.moments.count, album.postcards.count, album.stickers.count][section] }
        return section == 0 ? 1 : today
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if !collecting { return section == 0 ? "Today · UTC" : "Earlier rides · always open" }
        return ["Happy moments", "Venue postcards", "Wishes fulfilled"][section]
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if collecting && section == 0 && album.moments.isEmpty {
            return "Find a seat that makes a rider happy to add their portrait."
        }
        return nil
    }

    private func day(_ path: IndexPath) -> Int { path.section == 0 ? today : today - 1 - path.row }
    private func date(_ day: Int) -> String {
        format.string(from: epoch.addingTimeInterval(Double(day) * 86_400))
    }

    private func picture(_ venue: Venue, rider: Species? = nil) -> UIImage {
        let frame = CGRect(x: 0, y: 0, width: 104, height: 58)
        return UIGraphicsImageRenderer(size: frame.size).image { _ in
            Art.painting(venue.rawValue, "Assets/Venues", "jpg").draw(in: frame)
            if let rider {
                RuleArt.portrait(rider).draw(in: CGRect(x: 26, y: 3, width: 52, height: 52))
            }
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt path: IndexPath) -> UITableViewCell {
        let cell =
            tableView.dequeueReusableCell(withIdentifier: "entry")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "entry")
        var row = cell.defaultContentConfiguration()
        cell.accessoryType = collecting ? .none : .disclosureIndicator
        cell.selectionStyle = collecting ? .none : .default
        if !collecting {
            row.text = date(day(path))
            row.image = UIImage(systemName: path.section == 0 ? "sun.max.fill" : "calendar")
        } else if path.section == 0 {
            let moment = album.moments[path.row]
            row.text = moment.rider.riderName
            row.secondaryText = "\(moment.stop) · Seat \(moment.seat)"
            row.image = picture(moment.venue, rider: moment.rider)
        } else if path.section == 1 {
            let venue = album.postcards[path.row]
            row.text = venue.rawValue.capitalized
            row.image = picture(venue)
        } else {
            let sticker = album.stickers.values.sorted { $0.name < $1.name }[path.row]
            row.text = sticker.name
            row.image = UIImage(data: sticker.icon)
        }
        cell.contentConfiguration = row
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt path: IndexPath) {
        tableView.deselectRow(at: path, animated: true)
        guard !collecting, calendar.offers(day: day(path), today: today) else { return }
        do {
            let chosen = try DailySeat().generate(date: day(path))
            let label = date(day(path))
            dismiss(animated: true) { [play] in play?(label, chosen.stage) }
        } catch {
            let error = UIAlertController(
                title: "Couldn’t open this ride", message: "Try another date.", preferredStyle: .alert)
            error.addAction(UIAlertAction(title: "OK", style: .default))
            present(error, animated: true)
        }
    }
}
