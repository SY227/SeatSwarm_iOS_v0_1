import SpriteKit
import UIKit

private extension CGRect {
    var coordinates: [CGFloat] { [minX, minY, width, height] }
}

/// The gameplay camera masks sprites to its viewport. Auditing this entire
/// rectangle is conservative even if a zoomed vehicle only fills part of it.
@MainActor
final class FrameAudit: NSObject {
    struct Inventory: Encodable {
        let stage: Int
        let slots, drawn, hit: [Int]
        let propsClear: Bool
    }

    struct Split: Encodable {
        let compact, zoomRetained: Bool
        let safe, play, note, ticket, header: [CGFloat]
        let buttons: [[CGFloat]]
    }

    struct Sample: Encodable {
        let venue: String
        let stage: Int
        let tick: Int
        let moment: String
        let zoom: CGFloat
        let elapsed: Double
        let locked: Bool
        let held: Bool
        let happy: Bool
        let clean: Bool
        let count: String
        let expected: String
        let voice: String
        let previewVoice: String
        let commits: Int
        let verb: Bool
        let tablet: Bool
        let riderHeight: Int
        let slots, drawn: [Int]
        let pulses, demos: Int
        let markers: [String]
        let signs: [[CGFloat]]
        let expectedSigns: Int
        let canvas: [CGFloat]
        let safe: [CGFloat]
        let play: [CGFloat]
        let controls: [String: [CGFloat]]
        var pointSize: CGFloat?
        var panned: Bool?
        var landingProbe: String?
        var allSeats: [Inventory]?
        var splits: [Split]?
    }

    private var gallery = [String: Sample]()
    var enabled: Bool {
        #if DEBUG
            let flags = ProcessInfo.processInfo.arguments
            return flags.contains("-qaFrames") && flags.contains("-qaTour")
        #else
            return false
        #endif
    }

    func canvas() -> SKView {
        #if DEBUG
            if enabled && ProcessInfo.processInfo.arguments.contains("-qaSE") {
                return SECanvas(frame: .zero)
            }
        #endif
        return SKView(frame: .zero)
    }

    /// The clear banner is confined to the top strip. Measure its paper panel.
    private func frames(_ canvas: UIView) -> [String: CGRect] {
        var boxes = [String: CGRect]()
        func inspect(_ child: UIView) {
            guard !child.isHidden, child.alpha > 0 else { return }
            let id = child.accessibilityIdentifier ?? ""
            let box: UIView
            if id == "journey.entry", let entry = child as? RideCard,
                !entry.isUserInteractionEnabled, entry.backgroundColor == .clear
            {
                box = entry.panel
            } else if !id.isEmpty || child is UIControl || child is UILabel || child is UIImageView
                || child is RideCard || child is StoryControls
                || (child.backgroundColor?.cgColor.alpha ?? 0) > 0
            {
                box = child
            } else {
                child.subviews.forEach(inspect)
                return
            }
            let name = id.isEmpty ? String(describing: type(of: child)) : id
            let key = boxes[name] == nil ? name : name + "-\(boxes.count)"
            boxes[key] = box.convert(box.bounds, to: canvas)
            if let paper = child as? RideNote {
                inspect(paper.hintButton)
                inspect(paper.undoButton)
            }
        }
        canvas.subviews.forEach(inspect)
        return boxes
    }

    /// Require a textured and visible SKSpriteNode, rather than trusting
    /// the model count. Also hit-test each slot through the real room.
    func inventory(_ cabin: Cabin, state: State) -> Inventory {
        var drawn = [Int]()
        func walk(_ node: SKNode) {
            guard !node.isHidden && node.alpha > 0 else { return }
            if let name = node.name, name.hasPrefix("seat.slot."),
                let sprite = node as? SKSpriteNode, sprite.texture != nil,
                sprite.size.width > 0, sprite.size.height > 0
            {
                drawn.append(Int(name.dropFirst("seat.slot.".count)) ?? -1)
            }
            for child in node.children { walk(child) }
        }
        walk(cabin.root)
        let ids = state.venueLayout.slots.map { $0.id }
        let hit = ids.map { cabin.hit(cabin.head($0))?.raw ?? -1 }
        let clear = state.venueLayout.props.allSatisfy { prop in
            let rect: PlanRect
            switch prop {
            case .table(let area), .cart(let area), .speaker(let area), .cab(let area):
                rect = area
            }
            let midpoint = CGPoint(
                x: CGFloat(rect.x) + CGFloat(rect.width) / 2,
                y: Art.planSize.height - CGFloat(rect.y) - CGFloat(rect.height) / 2)
            return cabin.hit(midpoint) == nil
        }
        return Inventory(
            stage: state.stage.id, slots: ids.map(\.raw), drawn: drawn.sorted(), hit: hit,
            propsClear: clear)
    }

    func sample(
        _ owner: RideController, moment: String, elapsed: Double = 0, hovering: Move? = nil
    ) -> Sample {
        let game = owner.game
        let canvas = owner.view!
        canvas.layoutIfNeeded()
        let controls = frames(canvas)
        let label =
            owner.completionTicket.subviews.first {
                $0.accessibilityIdentifier == "ride.count"
            } as? UILabel
        func countText(_ room: State) -> String {
            let cast = room.stage.cast.filter { room.seating.seat(of: $0) != nil }
            let happy = cast.filter { who in
                room.rules(who).allSatisfy { !$0.need || room.satisfied($0.preference, for: who) }
            }
            return "\(happy.count)/\(cast.count)"
        }
        var expected = countText(game.bus)
        if let hovering, let state = game.bus.projected(hovering.mover, to: hovering.to) {
            let exact = game.bus.previewRisk(replacing: nil, pendingInput: false) == nil
            expected += " → " + (exact ? countText(state) : "~")
        }
        let signs = game.cabin.signs
        let missing = game.bus.stage.cast.filter { who in
            game.bus.seating.seat(of: who) != nil && signs.positions[who] == nil
                && game.bus.rules(who).contains { $0.need && !game.bus.satisfied($0.preference, for: who) }
        }
        let named = owner.riderMarkers.visible.allSatisfy { marker in
            marker.isAccessibilityElement && !(marker.accessibilityLabel ?? "").isEmpty
        }
        let seats = inventory(game.cabin, state: game.bus)
        return Sample(
            venue: game.bus.stage.venue.rawValue, stage: game.bus.stage.id, tick: game.bus.tick,
            moment: moment, zoom: game.cabin.zoom, elapsed: elapsed, locked: game.entryHeld,
            held: game.qaDragging, happy: game.bus.happy,
            clean: game.hasNoOverlay() && owner.noHUD(in: canvas) && named,
            count: label?.attributedText?.string ?? "", expected: expected,
            voice: owner.completionTicket.accessibilityLabel ?? "",
            previewVoice: owner.completionTicket.accessibilityValue ?? "",
            commits: game.bus.metrics.committed, verb: owner.note.verbVisible,
            tablet: canvas.traitCollection.userInterfaceIdiom == .pad,
            riderHeight: Int(ceil(236 * game.cabin.root.xScale * game.cabin.zoom)),
            slots: seats.slots, drawn: seats.drawn, pulses: signs.pulseCount, demos: game.demoCount,
            markers: missing.map { "rider.marker.\($0.rawValue)" },
            signs: game.cabin.signs.frames.map { $0.coordinates },
            expectedSigns: game.bus.stage.cast.filter { who in
                game.bus.seating.seat(of: who) != nil && game.bus.rules(who).contains { $0.need }
            }.count,
            canvas: canvas.bounds.coordinates,
            safe: canvas.bounds.inset(by: canvas.safeAreaInsets).coordinates,
            play: game.cabin.playFrame.coordinates, controls: controls.mapValues { $0.coordinates })
    }

    func recordGallery(_ owner: RideController, at documents: URL) throws {
        let row = sample(owner, moment: "overview")
        gallery[row.venue] = row
        try JSONEncoder().encode(gallery).write(
            to: documents.appendingPathComponent("TourLayout.json"), options: .atomic)
    }

    #if DEBUG
        private weak var controller: RideController?
        private let overlay = CAShapeLayer()
        private let viewport = CAShapeLayer()

        func install(on owner: RideController) {
            guard ProcessInfo.processInfo.arguments.contains("-showUIFrames") else { return }
            controller = owner
            let link = CADisplayLink(target: self, selector: #selector(drawFrames(_:)))
            link.preferredFramesPerSecond = 30
            link.add(to: .main, forMode: .common)
        }

        @objc private func drawFrames(_ display: CADisplayLink) {
            guard let owner = controller else { return display.invalidate() }
            guard let canvas = owner.viewIfLoaded as? SKView, canvas.scene === owner.game else {
                viewport.removeFromSuperlayer()
                overlay.removeFromSuperlayer()
                return
            }
            let padded = owner.game.cabin.playFrame.insetBy(dx: -8, dy: -8)
            let path = UIBezierPath()
            for box in frames(canvas).values { path.append(UIBezierPath(rect: box)) }
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            for line in [overlay, viewport] {
                if line.superlayer == nil { canvas.layer.addSublayer(line) }
                line.frame = canvas.bounds
                line.fillColor = UIColor.clear.cgColor
                line.zPosition = 10000
                line.lineWidth = 1.5
            }
            overlay.path = path.cgPath
            overlay.strokeColor = UIColor.systemPink.cgColor
            viewport.path = UIBezierPath(rect: padded).cgPath
            viewport.strokeColor = UIColor.systemCyan.cgColor
            CATransaction.commit()
        }
    #endif
}

#if DEBUG
    /// Do not inherit a home-indicator inset from the larger host phone.
    private final class SECanvas: SKView {
        override var safeAreaInsets: UIEdgeInsets { .zero }
    }

    /// The host runs the real SKView in a 667×375 pt child viewport on a
    /// standard simulator when the older SE runtime is unavailable.
    final class SEFrameHost: UIViewController {
        private let ride: RideController
        init(ride: RideController) {
            self.ride = ride
            super.init(nibName: nil, bundle: nil)
        }
        required init?(coder: NSCoder) { nil }
        override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
        override var prefersStatusBarHidden: Bool { true }
        override func viewDidLoad() {
            super.viewDidLoad()
            addChild(ride)
            view.addSubview(ride.view)
            ride.didMove(toParent: self)
        }
        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            ride.view.bounds = CGRect(x: 0, y: 0, width: 667, height: 375)
            ride.view.center = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        }
    }
#endif

#if DEBUG
    private enum FrameFailure: Error {
        case unsolved(Venue)
        case banner(String)
        case noCanvas
        case screenshotTimeout
    }

    extension RideController {
        private func auditNote(_ move: Move) async throws -> [FrameAudit.Sample] {
            var rows = [FrameAudit.Sample]()
            let sizes: [(String, UIContentSizeCategory)] = [
                ("type-large", .large), ("type-xxxl", .extraExtraExtraLarge),
                ("type-ax1", .accessibilityMedium), ("type-ax5", .accessibilityExtraExtraExtraLarge),
            ]
            for (name, category) in sizes {
                note.qaTextSize(category)
                var row = frameAudit.sample(self, moment: name)
                guard let points = note.qaReadablePointSize else {
                    throw FrameFailure.banner("Clipped or unlabelled note at " + name)
                }
                row.pointSize = points
                rows.append(row)
            }
            note.qaTextSize(nil)
            let hint = RideHint.next(after: nil, visible: game.cabin.hint?.level)
            note.hintButton.sendActions(for: .touchUpInside)
            guard game.cabin.hint?.level == hint.rawValue else {
                throw FrameFailure.banner("Hint did not advance one rung")
            }
            game.qaFrame(nil)
            let before = game.bus.hash
            guard SeatAccess.qaSwap(game, from: move.mover, to: move.to) else {
                throw FrameFailure.banner("VoiceOver move action failed")
            }
            // The actual actions enqueue a drop. Let the regular game loop commit it.
            for _ in 0..<120 {
                if game.bus.metrics.committed > 0 { break }
                guard note.verbVisible else { throw FrameFailure.banner("Instruction disappeared early") }
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            guard game.bus.metrics.committed == 1, game.bus.happy, !note.undoButton.isHidden else {
                throw FrameFailure.banner("VoiceOver drop did not land")
            }
            rows.append(frameAudit.sample(self, moment: "voice-swap"))
            note.undoButton.sendActions(for: .touchUpInside)
            guard game.bus.hash == before else { throw FrameFailure.banner("Undo changed prior state") }
            game.cabin.capture(zoom: 1)
            game.qaFrame(nil)
            rows.append(frameAudit.sample(self, moment: "undo"))
            return rows
        }

        private func auditPan(_ marker: UIControl, zoom: CGFloat) async throws {
            guard
                let rider = riderMarkers.riders.first(where: {
                    marker.accessibilityIdentifier == "rider.marker.\($0.rawValue)"
                }), let seat = game.bus.seating.seat(of: rider)
            else {
                throw FrameFailure.banner("Marker without a seated rider")
            }
            marker.sendActions(for: .touchUpInside)
            let play = game.cabin.playFrame
            for _ in 0..<50 {
                try await Task.sleep(nanoseconds: 20_000_000)
                let local = game.cabin.root.convert(game.cabin.head(seat), to: game)
                let p = game.convertPoint(toView: local)
                if abs(p.x - play.midX) <= 1 && abs(p.y - play.midY) <= 1 {
                    game.cabin.capture(zoom: zoom)
                    game.qaFrame(nil)
                    return
                }
            }
            throw FrameFailure.banner("Gutter tap failed to center rider")
        }

        /// Exercise actual UIKit buttons at full, two-thirds and one-third
        /// widths. Synthetic clipped targets stress the maximum occupancy.
        private func splitStudy(_ canvas: SKView) -> [FrameAudit.Split] {
            let attached = RiderMarkers()
            let cabin = Cabin()
            return [3, 2, 1].map { fraction in
                let width = floor(canvas.bounds.width * CGFloat(fraction) / 3)
                let safe = CGRect(x: 0, y: 0, width: width, height: canvas.bounds.height)
                let host = SECanvas(frame: safe)
                let plan = PlayWindow(safe: safe, tablet: true)
                let compact = PlayWindow.compact(safe, tablet: true)
                let viewport = Viewport(width: Int(plan.frame.width), height: Int(plan.frame.height))
                let targets = Species.allCases.map {
                    MarkerTarget(rider: $0, x: -2, y: 88, unhappy: true)
                }
                cabin.capture(zoom: 1.8)
                attached.install(in: host, cabin: cabin)
                let lane = compact ? 0 : Int(plan.frame.minX) - 13
                let markers = viewport.markers(for: targets, lane: lane)
                cabin.signs.markerUpdate?(markers, plan.frame, true)
                let buttons = attached.visible.map { $0.frame.coordinates }
                attached.remove()
                return FrameAudit.Split(
                    compact: compact, zoomRetained: abs(cabin.zoom - 1.8) < 0.001,
                    safe: safe.coordinates, play: plan.frame.coordinates,
                    note: plan.left.coordinates, ticket: plan.right.coordinates, header: plan.top.coordinates,
                    buttons: buttons)
            }
        }

        /// Each sample comes from the real scene and UIKit subviews, never an
        /// inferred rectangle from the offline model. Run only in isolated QA.
        func runFrameAudit(_ documents: URL) async throws {
            let ready = documents.appendingPathComponent("TourReady.txt")
            let ack = documents.appendingPathComponent("TourAck.txt")
            let output = documents.appendingPathComponent("TourFrames.json")
            var rows = [FrameAudit.Sample]()
            var checkedPan = false
            guard let canvas = view as? SKView, game.isolated, frameAudit.enabled else {
                throw FrameFailure.noCanvas
            }
            let capture = ProcessInfo.processInfo.arguments.contains("-qaShots")
            func signal(_ name: String) throws {
                try (name + "\n").write(to: ready, atomically: true, encoding: .utf8)
            }
            func waitForHost(_ name: String) async throws {
                for _ in 0..<600 {
                    if (try? String(contentsOf: ack, encoding: .utf8)) == name + "\n" { return }
                    try await Task.sleep(nanoseconds: 100_000_000)
                }
                throw FrameFailure.screenshotTimeout
            }
            func now() -> Double { ProcessInfo.processInfo.systemUptime }
            for venue in Venue.allCases {
                let candidates = stages.filter { $0.venue == venue }
                guard let route = candidates.first(where: { !State(stage: $0).happy }),
                    let path = Solver.path(State(stage: route), depth: 4), let move = path.first
                else { throw FrameFailure.unsolved(venue) }
                for zoom: CGFloat in [1, 1.55, 1.8] {
                    let still = capture && venue == .bus && zoom == 1
                    presentPage(.stage(route.id))
                    try await Task.sleep(nanoseconds: 125_000_000)
                    for _ in 0..<100 {
                        if canvas.scene === game && !canvas.isPaused && game.cabin.ready { break }
                        try await Task.sleep(nanoseconds: 100_000_000)
                    }
                    guard canvas.scene === game && game.cabin.ready && !canvas.isPaused else {
                        throw FrameFailure.noCanvas
                    }
                    game.cabin.capture(zoom: zoom)
                    game.qaFrame(nil)
                    let start = now()
                    qaEntry()
                    guard banner?.panel.accessibilityLabel == route.title else {
                        throw FrameFailure.banner("Unexpected entry title")
                    }
                    let entryTick = game.bus.tick
                    rows.append(frameAudit.sample(self, moment: "entry", elapsed: now() - start))
                    let heldPanel = still ? banner : nil
                    // Z0 waits for normal expiration. The two larger zooms
                    // use the first-touch shortcut, including the input gate.
                    if zoom != 1 { game.onEntrySkipped?() }
                    while game.entryHeld && now() - start <= 2 {
                        try await Task.sleep(nanoseconds: 20_000_000)
                        if game.entryHeld && (banner == nil || game.bus.tick != entryTick) {
                            throw FrameFailure.banner("simulation advanced during entry")
                        }
                    }
                    guard banner == nil, !game.entryHeld else { throw FrameFailure.banner("timeout") }
                    var active = frameAudit.sample(self, moment: "active", elapsed: now() - start)
                    if !checkedPan, let marker = riderMarkers.visible.first {
                        try await auditPan(marker, zoom: zoom)
                        active.panned = true
                        checkedPan = true
                    }
                    rows.append(active)
                    if let heldPanel {
                        // The timed check already saw this exact panel disappear.
                        // Hold a separate paused still for slow simctl hosts.
                        canvas.isPaused = true
                        canvas.addSubview(heldPanel)
                        try await Task.sleep(nanoseconds: 200_000_000)
                        try signal("entry")
                        try await waitForHost("entry")
                        heldPanel.removeFromSuperview()
                        canvas.isPaused = false
                    }
                    if route.isTutorial && zoom == 1 {
                        let tap = now()
                        game.qaTap(.duckling)
                        let shown = now() - tap
                        let voice = note.accessibilityElements?.first as? UIAccessibilityElement
                        guard voice?.accessibilityLabel?.contains("Wants to sit with Mum") == true else {
                            throw FrameFailure.banner("Tap did not open the Duckling note")
                        }
                        try await Task.sleep(nanoseconds: 350_000_000)
                        game.qaTap(.duckling)
                        guard voice?.accessibilityLabel?.contains("Today") == true else {
                            throw FrameFailure.banner("Tap did not restore Today")
                        }
                        let result = documents.appendingPathComponent("ReadNote.txt")
                        try "Tap handler to rule note in ms = \(shown * 1000)".write(
                            to: result, atomically: true, encoding: .utf8)
                        if BuildOptions.lessons && game.preferences.hints {
                            for _ in 0..<600 {
                                if game.demoCount > 0 { break }
                                try await Task.sleep(nanoseconds: 20_000_000)
                            }
                            guard game.cabin.signs.pulseCount > 0 && game.demoCount > 0 else {
                                throw FrameFailure.banner("First wish was not demonstrated")
                            }
                        }
                        rows += try await auditNote(move)
                    }
                    let point = game.cabin.feet(move.from).mixed(game.cabin.feet(move.to), 0.72)
                    game.qaFrame(Lift(rider: move.mover, position: point.adding(0, 80), target: move.to))
                    try await Task.sleep(nanoseconds: 120_000_000)
                    rows.append(frameAudit.sample(self, moment: "drag", hovering: move))
                    if still {
                        try signal("drag")
                        try await waitForHost("drag")
                    }
                    game.qaFrame(nil, solution: path)
                    try await Task.sleep(nanoseconds: 120_000_000)
                    rows.append(frameAudit.sample(self, moment: "happy"))
                    try JSONEncoder().encode(rows).write(to: output, options: .atomic)
                }
            }
            guard !rows.isEmpty else { throw FrameFailure.noCanvas }
            let landing = game.qaFeedbackVariant()
            guard landing.hasPrefix("PASS") else { throw FrameFailure.banner(landing) }
            rows[rows.count - 1].landingProbe = landing
            // Read the actual draw path, including irregular rooms 15, 23
            // and 24. This isolated camera audit never changes saved rides.
            let wasPaused = canvas.isPaused
            canvas.isPaused = true
            var rooms = [FrameAudit.Inventory]()
            for stage in stages {
                let state = State(stage: stage)
                game.cabin.reset()
                game.prewarm.prepare(state)
                while !game.prewarm.ready { try await Task.sleep(nanoseconds: 10_000_000) }
                game.cabin.configure(state)
                game.cabin.draw(state, lift: nil, focus: nil, time: 0, idle: 0, reduced: true)
                rooms.append(frameAudit.inventory(game.cabin, state: state))
            }
            game.prewarm.prepare(game.bus)
            while !game.prewarm.ready { try await Task.sleep(nanoseconds: 10_000_000) }
            game.cabin.configure(game.bus)
            canvas.isPaused = wasPaused
            rows[rows.count - 1].allSeats = rooms
            if canvas.traitCollection.userInterfaceIdiom == .pad {
                rows[rows.count - 1].splits = splitStudy(canvas)
            }
            game.qaFrame(nil)
            try JSONEncoder().encode(rows).write(to: output, options: .atomic)
            try await qaNavigation()
            try signal("done")
        }
    }
#endif
