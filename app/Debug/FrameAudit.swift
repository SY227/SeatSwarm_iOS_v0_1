import SpriteKit
import UIKit

private extension CGRect {
    var coordinates: [CGFloat] { [minX, minY, width, height] }
}

/// The gameplay camera masks sprites to its viewport. Auditing this entire
/// rectangle is conservative even if a zoomed vehicle only fills part of it.
@MainActor
final class FrameAudit: NSObject {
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
        let signs: [[CGFloat]]
        let expectedSigns: Int
        let canvas: [CGFloat]
        let safe: [CGFloat]
        let play: [CGFloat]
        let controls: [String: [CGFloat]]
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
        }
        canvas.subviews.forEach(inspect)
        return boxes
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
            expected += " → " + countText(state)
        }
        return Sample(
            venue: game.bus.stage.venue.rawValue, stage: game.bus.stage.id, tick: game.bus.tick,
            moment: moment, zoom: game.cabin.zoom, elapsed: elapsed, locked: game.entryHeld,
            held: game.qaDragging, happy: game.bus.happy,
            clean: game.hasNoOverlay() && owner.noHUD(in: canvas),
            count: label?.attributedText?.string ?? "", expected: expected,
            voice: owner.completionTicket.accessibilityLabel ?? "",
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
        /// Each sample comes from the real scene and UIKit subviews, never an
        /// inferred rectangle from the offline model. Run only in isolated QA.
        func runFrameAudit(_ documents: URL) async throws {
            let ready = documents.appendingPathComponent("TourReady.txt")
            let ack = documents.appendingPathComponent("TourAck.txt")
            let output = documents.appendingPathComponent("TourFrames.json")
            var rows = [FrameAudit.Sample]()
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
                    rows.append(frameAudit.sample(self, moment: "active", elapsed: now() - start))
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
            try signal("done")
        }
    }
#endif
