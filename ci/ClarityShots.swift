// Test driver only. Mounted into an isolated simulator copy by clarity-shots.sh.
import SpriteKit
import UIKit
import Accessibility

@MainActor
enum ClarityViewport {
    static let key: String = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-qaClarity"), index + 1 < args.count else { return "" }
        return args[index + 1]
    }()
    static let sizes: [String: CGSize] = [
        "iPhone": CGSize(width: 874, height: 402), "SE": CGSize(width: 667, height: 375),
        "iPad": CGSize(width: 1376, height: 1032), "narrow": CGSize(width: 458, height: 1032)
    ]
    static var size: CGSize { sizes[key] ?? sizes["iPhone"]! }
    static var pad: Bool { key == "narrow" || key == "iPad" }
}
final class ClarityCanvas: SKView {
    override var safeAreaInsets: UIEdgeInsets {
        switch ClarityViewport.key {
        case "iPhone": return UIEdgeInsets(top: 0, left: 62, bottom: 20, right: 62)
        case "SE": return .zero
        default: return UIEdgeInsets(top: 0, left: 0, bottom: 25, right: 0)
        }
    }
}

final class ClarityHost: UIViewController {
    private let ride: RideController
    init(_ ride: RideController) { self.ride = ride; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }
    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        addChild(ride)
        setOverrideTraitCollection(UITraitCollection(userInterfaceIdiom: ClarityViewport.pad ? .pad : .phone), forChild: ride)
        ride.view.bounds = CGRect(origin: .zero, size: ClarityViewport.size)
        view.addSubview(ride.view)
        ride.didMove(toParent: self)
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = ClarityViewport.size
        let factor = min(view.bounds.width / size.width, view.bounds.height / size.height)
        ride.view.bounds = CGRect(origin: .zero, size: size)
        ride.view.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        ride.view.transform = CGAffineTransform(scaleX: factor, y: factor)
    }
}
private extension CGRect {
    var audit: [CGFloat] { [minX, minY, width, height] }
}
extension RideController {
    func clarityGallery(_ documents: URL) {
        let ready = documents.appendingPathComponent("ClarityReady.txt")
        let ack = documents.appendingPathComponent("ClarityAck.txt")
        Task { @MainActor in
            do {
                @MainActor func next(_ name: String) async throws {
                    try await Task.sleep(nanoseconds: 400_000_000)
                    // A headless iPad may keep a portrait window. Record the outer
                    // host independently from the landscape or narrow child.
                    guard let outer = self.view.window?.bounds else { throw NSError(domain: "No window", code: 2) }
                    let orientation = outer.width > outer.height ? "landscape" : "portrait"
                    try orientation.write(to: documents.appendingPathComponent("ClarityWindow.txt"),
                                          atomically: true, encoding: .utf8)
                    try name.write(to: ready, atomically: true, encoding: .utf8)
                    for _ in 0..<1800 {
                        if (try? String(contentsOf: ack, encoding: .utf8)) == name { return }
                        try await Task.sleep(nanoseconds: 100_000_000)
                    }
                    throw NSError(domain: "Capture timeout", code: 1)
                }
                let key = ClarityViewport.key
                for id in [1, 9, 25, 41] {
                    presentPage(.stage(id))
                    dismissEntry()
                    game.cabin.capture(zoom: 1)
                    try await Task.sleep(nanoseconds: 900_000_000)
                    view.layoutIfNeeded()
                    (view as? SKView)?.isPaused = true
                    game.qaFrame(nil)
                    note.layoutIfNeeded()
                    let room = game.bus
                    let safe = view.bounds.inset(by: view.safeAreaInsets)
                    var data: [String: Any] = [
                        "device": key, "stage": room.stage.id, "safe": safe.audit,
                        "view": view.bounds.audit, "play": game.cabin.playFrame.audit,
                        "controllerTablet": traitCollection.userInterfaceIdiom == .pad,
                        "canvasTablet": view.traitCollection.userInterfaceIdiom == .pad,
                        "note": note.frame.audit, "ticket": completionTicket.frame.audit,
                        "pause": ticket.frame.audit, "cast": room.stage.cast.count,
                        "clean": noHUD(in: view) && game.hasNoOverlay()
                    ]
                    let name = key + "-" + String(id)
                    try await next(name)
                    #if CLARITY_AFTER
                        let state = RuleReadout(room)
                        let labels = completionTicket.subviews.compactMap { $0 as? UILabel }
                        let counts = Set(labels.compactMap { $0.attributedText?.string })
                        let liveCounts = labels.filter { $0.accessibilityIdentifier == "ride.count" }
                        let total = state.pips.count
                        guard liveCounts.count == 1, let activeCount = liveCounts.first, !activeCount.isHidden,
                            activeCount.attributedText?.string == "\(state.happy)/\(total)",
                            (0...total).allSatisfy({ counts.contains("\($0)/\(total)") }) else {
                            throw NSError(domain: "Missing prepared ticket count", code: id)
                        }
                        data["preparedCounts"] = total + 1
                        // With the real SKView paused, exercise all footer arrangements.
                        // Return to the live controller's values before continuing the tour.
                        if id == 41 {
                            let originalHint = !note.hintButton.isHidden
                            let originalUndo = !note.undoButton.isHidden
                            let live = RuleReadout(room)
                            var single: UIButton?
                            for (hint, undo) in [(true, false), (true, true), (true, false),
                                                 (false, true), (false, false), (originalHint, originalUndo)] {
                                note.setTools(hints: hint, canUndo: undo)
                                note.update(live, reduced: true, room: room)
                                note.layoutIfNeeded()
                                let active = [note.undoButton, note.hintButton].filter { !$0.isHidden }
                                let spoken = (note.accessibilityElements ?? []).compactMap { $0 as? UIButton }
                                let exposed = note.subviews.compactMap { $0 as? UIButton }.filter { !$0.isHidden }
                                guard active.elementsEqual(spoken, by: { $0 === $1 }),
                                    active.count == exposed.count,
                                    note.hintButton.isHidden == !hint, note.undoButton.isHidden == !undo else {
                                    throw NSError(domain: "Inactive footer exposed", code: id)
                                }
                                for button in active {
                                    let point = CGPoint(x: button.frame.midX, y: button.frame.midY)
                                    guard note.bounds.contains(button.frame), button.bounds.height >= 44,
                                        note.hitTest(point, with: nil) === button else {
                                        throw NSError(domain: "Footer target unreachable", code: id)
                                    }
                                }
                                if hint && !undo {
                                    if let single, single !== note.hintButton {
                                        throw NSError(domain: "Single Hint was rebuilt", code: id)
                                    }
                                    single = note.hintButton
                                }
                            }
                            data["footerTransitions"] = 6
                            let opening = note.peekRows
                            let scroll = note.peekScroll.contentOffset
                            var shifted = room
                            let turn = room.stage.timeline[1].at
                            while shifted.tick < turn { shifted.advance() }
                            let changed = RuleReadout(shifted)
                            var expected = PeekList()
                            expected.refresh(shifted, reading: changed, dragging: false)
                            note.update(changed, reduced: true, room: shifted)
                            guard note.qaPeekMatches, note.peekRows == expected.rows,
                                opening != note.peekRows, note.peekScroll.contentOffset == scroll else {
                                throw NSError(domain: "Stale scenery wish or spoken order", code: id)
                            }
                            note.update(live, reduced: true, room: room)
                            guard note.qaPeekMatches, note.peekRows == opening else {
                                throw NSError(domain: "Stale wish after returning", code: id)
                            }
                            data["sceneryReturn"] = true
                        }
                        let buttons = note.peekButtons
                        let rows = note.peekRows
                        data["scroll"] = note.peekScroll.bounds.height
                        data["minimumFont"] = note.peekFontSize
                        data["labels"] = buttons.map { $0.accessibilityLabel ?? "" }
                        data["elements"] = buttons.map { $0.isAccessibilityElement && $0.isEnabled && !$0.isHidden }
                        data["texts"] = rows.map { $0.text }
                        data["expected"] = rows.map { $0.spoken }
                        data["direction"] = Adjacency.directions(in: room.graph)
                        data["usesReach"] = rows.map { row -> Bool in
                            switch row.glyph {
                            case .near, .avoid, .company, .alone, .nearGroup, .freshAir, .quiet: return true
                            case .bakery, .window, .sightline, .openView, .scenery, .likesNoise, .sheltered,
                                .faceTravel, nil: return false
                            }
                        }
                        data["rowHeight"] = buttons.map { $0.bounds.height }
                        data["seats"] = room.graph.ids.map { SeatAccess.neighbourhood($0, in: room, quiet: false) }
                        data["hits"] = game.cabin.auditRingHits(room)
                        data["moves"] = completionTicket.receipt == MoveReceipt(room)
                            && completionTicket.accessibilityCustomContent?.first?.value == MoveReceipt(room).spoken
                        let preferred = rows.firstIndex { row in
                            guard let seat = room.seating.seat(of: row.rider) else { return false }
                            let kinds = Adjacency.neighbours(of: seat, in: room.graph).map { $0.kind }
                            return id == 25 ? kinds.contains(.rowBehind) : (id == 9 ? kinds.contains(.facing) : !kinds.isEmpty)
                        } ?? 0
                        if buttons.indices.contains(preferred), rows.indices.contains(preferred) {
                            let rider = rows[preferred].rider
                            buttons[preferred].sendActions(for: .touchUpInside)
                            (view as? SKView)?.isPaused = false
                            let seat = room.seating.seat(of: rider)
                            data["selected"] = seat != nil && game.cabin.ring.origin == seat
                            data["name"] = rider.riderName
                            data["spoken"] = (note.accessibilityElements?.first as? UIAccessibilityElement)?.accessibilityLabel ?? ""
                        }
                        try await next(name + "-ring")
                    #endif
                    try JSONSerialization.data(withJSONObject: data, options: .sortedKeys).write(
                        to: documents.appendingPathComponent(name + ".json"), options: .atomic)
                    (view as? SKView)?.isPaused = false
                }
                #if MODES_AFTER
                    guard StoryLedger.book.stamps == Set(StoryBook.all),
                        StoryLedger.carried == Keepsake.allCases else {
                        throw NSError(domain: "Legacy keepsake decoding", code: 1)
                    }
                    let jobs: [CommuterChoice] = [
                        .rush(.bus, seed: RushSeed(227), index: 1),
                        .remix(.cafe), .remix(.wedding),
                        .rush(.concert, seed: RushSeed(228), index: 12),
                    ]
                    for (index, choice) in jobs.enumerated() {
                        guard let route = choice.verified(in: stages) else {
                            throw NSError(domain: "Missing verified route", code: index)
                        }
                        commuter = route
                        presentPage(.stage(route.stage.id))
                        dismissEntry()
                        game.cabin.capture(zoom: 1)
                        try await Task.sleep(nanoseconds: 800_000_000)
                        view.layoutIfNeeded()
                        (view as? SKView)?.isPaused = true
                        game.qaFrame(nil)
                        note.layoutIfNeeded()
                        if case .remix = route {
                            completionTicket.mastery = [.par, .ripple, .remix]
                        }
                        completionTicket.layoutIfNeeded()
                        let name = key + "-mode-" + String(index)
                        let charms = game.cabin.root["//storyKeepsake"].filter {
                            !$0.isHidden && $0.alpha > 0 && !$0.isUserInteractionEnabled
                                && $0.zPosition == -8 && $0 is SKSpriteNode
                        }
                        let sample: [String: Any] = [
                            "keepsakes": charms.count,
                            "textureMisses": Art.missesDuringPlay,
                            "rasterizations": Art.rendersDuringPlay,
                            "device": key, "venue": game.bus.stage.venue.rawValue,
                            "play": game.cabin.playFrame.audit,
                            "ticket": completionTicket.frame.audit, "pause": ticket.frame.audit,
                            "note": note.frame.audit, "gauge": completionTicket.rushClock != nil,
                            "stamps": completionTicket.mastery.count,
                            "clean": noHUD(in: view) && game.hasNoOverlay(),
                            "hits": game.cabin.auditRingHits(game.bus),
                            "texts": note.peekRows.map { $0.text },
                        ]
                        try JSONSerialization.data(withJSONObject: sample, options: .sortedKeys).write(
                            to: documents.appendingPathComponent(name + ".json"), options: .atomic)
                        try await next(name)
                        (view as? SKView)?.isPaused = false
                    }
                    // Isolated Concert fixture, after the actual mode samples. The audio queue
                    // must consume the cue and cadence in order with the real prepared players.
                    @MainActor func drained() async {
                        await withCheckedContinuation { (ready: CheckedContinuation<Void, Never>) in
                            game.sound.afterPreparation { ready.resume() }
                        }
                    }
                    game.sound.configure(sound: true, music: true)
                    game.sound.start()
                    await drained()
                    game.sound.chain(3)
                    await drained()
                    game.sound.resolve()
                    await drained()
                    try ClarityTiming.export(to: documents, file: key + "-mix.json")
                    commuter = nil
                    let stories: [(String, AppScreen)] = [
                        ("postcard", .transition(9)), ("festival", .ending(.lanternNight)),
                        ("home", .ending(.quietRideHome)),
                    ]
                    for (name, page) in stories {
                        presentPage(page)
                        try await next(key + "-" + name)
                        for item in Keepsake.allCases {
                            guard let pin = (view as? SKView)?.scene?.childNode(withName: "//keepsake." + item.rawValue),
                                  pin.isAccessibilityElement, let text = pin.accessibilityLabel,
                                  (1...12).contains(text.split(separator: " ").count)
                            else { throw NSError(domain: "Missing souvenir on " + name, code: 1) }
                        }
                    }
                    presentPage(.menu)
                    let menu = CommuterMenu.departures(from: self)
                    addChild(menu)
                    menu.view.frame = view.bounds
                    view.addSubview(menu.view)
                    menu.didMove(toParent: self)
                    guard let switcher = menu.view.subviews.compactMap({ $0 as? UISegmentedControl }).first,
                        let list = menu.view.subviews.compactMap({ $0 as? UIScrollView }).first else {
                        throw NSError(domain: "Missing commuter menu", code: 1)
                    }
                    for mode in 0...1 {
                        switcher.selectedSegmentIndex = mode
                        switcher.sendActions(for: .valueChanged)
                        menu.view.layoutIfNeeded()
                        let buttons = list.subviews.compactMap { $0 as? UIButton }
                        let area = CGRect(origin: .zero, size: list.contentSize).insetBy(dx: -1, dy: -1)
                        guard buttons.count == 6, buttons.allSatisfy({ item in
                            item.bounds.height >= 44 && item.bounds.width >= 44 && area.contains(item.frame)
                                && !(item.accessibilityLabel ?? "").isEmpty
                                && !(item.accessibilityValue ?? "").isEmpty
                                && !buttons.contains { $0 !== item && $0.frame.intersects(item.frame) }
                        }) else { throw NSError(domain: "Departure ticket layout", code: mode) }
                        try await next(key + "-departures-" + String(mode))
                    }
                    menu.willMove(toParent: nil)
                    menu.view.removeFromSuperview()
                    menu.removeFromParent()
                #endif
                try "done".write(to: ready, atomically: true, encoding: .utf8)
            } catch {
                try? ("FAIL " + String(describing: error)).write(to: ready, atomically: true, encoding: .utf8)
            }
        }
    }
}
