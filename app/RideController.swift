import UIKit
import SpriteKit

/// The campaign selects rooms. Only RideSession advances the simulation.
final class RideController: UIViewController {
    let game = RideScene(size: CGSize(width: 844, height: 390))
    let stages = (try? StageCatalog.load()) ?? []
    private let arguments = ProcessInfo.processInfo.arguments
    private let progressFile = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Journey.json")
    private var active = true
    private var launched = false
    private var controls: StoryControls?
    private var storyFlow = true
    private var inRoom = false
    private var catalogue: SKView { view as! SKView }
    var settingsOpen = false
    var tourIndex = 0
    var tourProfile = ""
    var tour: Bool { arguments.contains("-qaTour") }
    lazy var journey: Journey = {
        let threshold = option("-endingThreshold") ?? 70
        let bytes = tour ? nil : try? Data(contentsOf: progressFile)
        return Journey.load(bytes, stages: stages, threshold: threshold)
    }()
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    private func option(_ key: String) -> Int? {
        guard let index = arguments.firstIndex(of: key), index + 1 < arguments.count else { return nil }
        return Int(arguments[index + 1])
    }

    override func loadView() {
        let canvas = SKView(frame: .zero)
        canvas.backgroundColor = Art.shadow
        canvas.preferredFramesPerSecond = Ride.hz
        canvas.ignoresSiblingOrder = true
        canvas.isMultipleTouchEnabled = true
        canvas.showsFPS = false
        canvas.showsNodeCount = false
        view = canvas
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        game.scaleMode = .resizeFill
        game.isolated = tour || arguments.contains("-qaReplay")
        game.measuring = tour
        let undo = UITapGestureRecognizer(target: self, action: #selector(undoRide))
        undo.numberOfTouchesRequired = 2
        view.addGestureRecognizer(undo)
        let leave = UISwipeGestureRecognizer(target: self, action: #selector(leaveRoom))
        leave.direction = .down
        leave.numberOfTouchesRequired = 2
        view.addGestureRecognizer(leave)
        #if DEBUG
            installLab()
        #endif
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard !launched, view.bounds.width > view.bounds.height, view.bounds.height > 0 else { return }
        launched = true
        game.size = view.bounds.size
        if tour {
            beginTour()
            return
        }
        let direct = ["-classic", "-demo", "-replayLast", "-stage", "-qaReplay", "-noStory"]
        storyFlow = !direct.contains(where: arguments.contains) && !stages.isEmpty
        if storyFlow {
            if journey.hasSave && !arguments.contains("-opening") { journey.send(.skip) }
            game.onFinish = { [weak self] id, happy in
                guard let self, self.journey.screen == .stage(id) else { return }
                self.receive(.complete(happyTicks: happy))
            }
            presentPage(journey.screen)
        } else {
            let id = arguments.contains("-classic") ? 0 : (option("-stage") ?? 1)
            presentPage(.stage(id))
            if arguments.contains("-qaReplay") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    guard let self else { return }
                    RideLog.runQA(
                        clean: self.game.hasNoOverlay() && self.game.cabin.ready
                            && self.game.bus.stage.id == self.stages.first?.id)
                }
            }
        }
    }

    private func receive(_ event: FlowEvent) {
        guard !tour, journey.send(event) else { return }
        do {
            try journey.encoded().write(to: progressFile, options: .atomic)
        } catch {
            print("Could not save journey", error)
        }
        if case .change = event {
            game.sound.configure(sound: journey.preferences.sound, music: journey.preferences.music)
            game.preferences = journey.preferences
            return
        }
        presentPage(journey.screen)
    }

    func presentPage(_ page: AppScreen, focus: Int? = nil) {
        let canvas = catalogue
        controls?.removeFromSuperview()
        controls = nil
        canvas.accessibilityElements = nil
        let options = journey.preferences
        let reduced = options.reduced || UIAccessibility.isReduceMotionEnabled
        game.preferences = options
        game.sound.configure(sound: options.sound, music: options.music)
        if case .stage(let id) = page {
            inRoom = true
            let route = stages.first { $0.id == id } ?? .legacy
            game.size = canvas.bounds.size
            game.reset(
                seed: 227, guarded: !arguments.contains("-free"), stage: route,
                systemic: !arguments.contains("-visualOnly"))
            if canvas.scene !== game { canvas.presentScene(game) }
            game.refreshAccess()
        } else {
            inRoom = false
            game.sound.enter(nil)
            let destination: Venue? = {
                if case .transition(let id) = page { return stages.first { $0.id == id }?.venue }
                return nil
            }()
            let scene = Postcard(
                size: canvas.bounds.size, page: page, next: destination, reduced: reduced, still: tour)
            scene.onEvent = { [weak self, weak scene] event in
                guard let self, let scene, self.catalogue.scene === scene else { return }
                self.receive(event)
            }
            scene.playCue = { [weak self] name in self?.game.sound.cue(name) }
            canvas.presentScene(scene)
            if [.map, .menu, .settings].contains(page) {
                let overlay = StoryControls(
                    frame: canvas.bounds, page: page, journey: journey, stages: stages, focus: focus)
                overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                overlay.select = { [weak self] action in
                    self?.game.sound.cue("land")
                    self?.receive(action)
                }
                canvas.addSubview(overlay)
                controls = overlay
            }
        }
        setRunning(active)
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }

    @objc private func undoRide() { if inRoom { game.undo() } }
    @objc private func leaveRoom() {
        guard inRoom, storyFlow, !tour, !game.awaitingAdvance else { return }
        game.saveProgress()
        receive(.back)
    }
    override func accessibilityPerformEscape() -> Bool {
        if inRoom && storyFlow { leaveRoom(); return true }
        if journey.screen == .map || journey.screen == .settings { receive(.back); return true }
        return false
    }
    func setRunning(_ enabled: Bool) {
        active = enabled
        let playing = enabled && !settingsOpen
        (viewIfLoaded as? SKView)?.isPaused = !playing
        guard launched else { return }
        game.running(playing && inRoom)
        if playing { game.sound.start() } else { game.sound.pause() }
    }
    func resumeLab() {
        settingsOpen = false
        setRunning(active)
    }
}
