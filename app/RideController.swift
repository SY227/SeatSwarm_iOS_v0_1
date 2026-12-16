import UIKit
import SpriteKit

/// Owns navigation, lifecycle and the ticket controls. Only RideSession advances a room.
final class RideController: UIViewController, UIGestureRecognizerDelegate {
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
    private var rotate: RideCard?
    private var card: RideCard?
    private var banner: RideCard?
    private var paused = false
    private var showingResult = false
    private var storeGate = false
    private var continueRide = false
    private let store = PassStore()
    private let radio = RideTicket("Sound settings", symbol: "radio.fill", id: "journey.radio")
    let ticket = RideTicket("Pause journey", symbol: "pause.fill", id: "journey.pause")
    let hurry = RideTicket("Hold to travel faster", symbol: "forward.fill", id: "journey.fast")
    var settingsOpen = false
    var tourIndex = 0
    var tourProfile = ""
    var tour: Bool { arguments.contains("-qaTour") }
    lazy var journey: Journey = {
        let bytes = tour ? nil : try? Data(contentsOf: progressFile)
        return Journey.load(bytes, validatedStages: stages)
    }()
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        traitCollection.userInterfaceIdiom == .pad && !tour ? .all : .landscape
    }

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
        let zoom = UIPinchGestureRecognizer(target: self, action: #selector(pinchRide(_:)))
        undo.require(toFail: zoom)
        undo.delegate = self
        zoom.delegate = self
        view.addGestureRecognizer(zoom)
        view.addGestureRecognizer(undo)
        ticket.addTarget(self, action: #selector(openPause), for: .touchUpInside)
        radio.addTarget(self, action: #selector(toggleRadio), for: .touchUpInside)
        hurry.addTarget(self, action: #selector(speedUp), for: .touchDown)
        hurry.addTarget(
            self, action: #selector(slowDown),
            for: [.touchCancel, .touchDragExit, .touchUpInside, .touchUpOutside])
        game.onFastAvailable = { [weak self] available in
            guard let self, self.inRoom else { return }
            self.hurry.isHidden = !available || self.tour
            self.catalogue.accessibilityElements = nil
        }
        game.onEntrySkipped = { [weak self] in self?.removeBanner() }
        store.change = { [weak self] in
            guard let self else { return }
            self.controls?.unlocked = self.store.full
            if self.storeGate && self.store.full { self.presentPage(self.journey.screen) }
        }
        store.message = { [weak self] in self?.notice($0) }
        #if DEBUG
            installLab()
        #endif
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard view.bounds.height > 0, view.bounds.width > 0 else { return }
        guard view.bounds.width > view.bounds.height else {
            if rotate == nil {
                let page = RideCard(frame: view.bounds)
                page.backgroundColor = RideCard.ink
                page.line("A wider view")
                page.line(
                    "Rotate your device or widen this window to see all the seats.", size: 16, detail: true)
                view.addSubview(page)
                rotate = page
                checkpoint()
                setRunning(active)
            }
            return
        }
        let safe = view.bounds.inset(by: view.safeAreaInsets)
        ticket.frame = CGRect(x: safe.minX + 6, y: safe.minY + 3, width: 58, height: 48)
        hurry.frame = CGRect(x: safe.maxX - 64, y: safe.minY + 3, width: 58, height: 48)
        radio.frame = hurry.frame
        if rotate != nil {
            rotate?.removeFromSuperview()
            rotate = nil
            setRunning(active)
        }
        if inRoom && game.cabin.ready { game.cabin.layout(view.bounds.size) }
        guard !launched else { return }
        launched = true
        game.size = view.bounds.size
        if tour { beginTour(); return }
        let direct = ["-classic", "-demo", "-replayLast", "-stage", "-qaReplay", "-noStory"]
        #if DEBUG
            storyFlow = !direct.contains(where: arguments.contains) && !stages.isEmpty
        #else
            storyFlow = !game.isolated && !stages.isEmpty
        #endif
        if storyFlow {
            store.start()
            if journey.hasSave && !arguments.contains("-opening") { journey.send(.skip) }
            game.onFinish = { [weak self] id, happy in self?.finish(id: id, happy: happy) }
            presentPage(journey.screen)
        } else {
            let id = arguments.contains("-classic") ? 0 : (option("-stage") ?? 1)
            presentPage(.stage(id))
            if arguments.contains("-qaReplay") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    guard let self else { return }
                    RideLog.runQA(
                        clean: self.game.hasNoOverlay() && self.game.cabin.ready && self.ticketIsVisible
                            && self.game.bus.stage.id == self.stages.first?.id)
                }
            }
        }
    }
    private func saveJourney() {
        guard !tour else { return }
        do {
            try journey.encoded().write(to: progressFile, options: .atomic)
        } catch {
            print("Could not save journey", error)
        }
    }
    private func receive(_ event: FlowEvent) {
        guard !tour else { return }
        var choice = event
        if event == .resume, let saved = RideSession.savedStageID, journey.unlocked(saved) {
            choice = .play(saved)
            continueRide = true
        }
        guard journey.send(choice) else { return }
        saveJourney()
        if case .change = event {
            game.sound.configure(sound: journey.preferences.sound, music: journey.preferences.music)
            game.preferences = journey.preferences
            return
        }
        presentPage(journey.screen)
    }
    private func removeBanner() { banner?.removeFromSuperview(); banner = nil }
    private func removeCard() { card?.removeFromSuperview(); card = nil }
    private func show(_ page: RideCard) {
        removeCard()
        view.accessibilityElements = nil
        view.addSubview(page)
        card = page
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }
    private func addControls(_ page: AppScreen, focus: Int? = nil) {
        let overlay = StoryControls(
            frame: view.bounds, page: page, journey: journey, stages: stages, focus: focus)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.unlocked = store.full
        if !store.preview && !tour {
            overlay.restore = { [weak self] in self?.store.request(restore: true) }
            overlay.unlock = { [weak self] in self?.store.request(restore: false) }
        }
        overlay.select = { [weak self] event in
            guard let self else { return }
            if self.paused && event == .back { self.resumeRide(); return }
            self.game.sound.cue("land")
            self.receive(event)
        }
        view.addSubview(overlay)
        controls = overlay
    }
    func presentPage(_ page: AppScreen, focus: Int? = nil) {
        let canvas = catalogue
        controls?.removeFromSuperview()
        controls = nil
        removeBanner()
        removeCard()
        radio.removeFromSuperview()
        ticket.removeFromSuperview()
        hurry.removeFromSuperview()
        canvas.accessibilityElements = nil
        showingResult = false
        paused = false
        storeGate = false
        inRoom = false
        let options = journey.preferences
        let reduced = options.reduced || UIAccessibility.isReduceMotionEnabled
        game.preferences = options
        game.sound.configure(sound: options.sound, music: options.music)
        if case .stage(let id) = page {
            let route = stages.first { $0.id == id } ?? .legacy
            if !tour && storyFlow && route.id > 8 && !store.full {
                showPass()
                return
            }
            inRoom = true
            hurry.isHidden = true
            game.size = canvas.bounds.size
            game.reset(
                seed: 227, guarded: !arguments.contains("-free"), stage: route,
                systemic: !arguments.contains("-visualOnly"))
            let restored = continueRide && game.restorePausedRide()
            continueRide = false
            if canvas.scene !== game { canvas.presentScene(game) }
            game.cabin.layout(canvas.bounds.size)
            canvas.addSubview(ticket)
            canvas.addSubview(hurry)
            if route.isTutorial && storyFlow && !tour && game.sound.outputIsZero
                && !UserDefaults.standard.bool(forKey: "didShowJourneyRadio")
            {
                radio.accessibilityLabel = options.sound ? "Turn radio off" : "Turn radio on"
                canvas.addSubview(radio)
                UserDefaults.standard.set(true, forKey: "didShowJourneyRadio")
            }
            if storyFlow && !tour && !restored {
                game.cabin.establish(reduced: reduced)
                let entry = RideCard(frame: canvas.bounds, banner: true)
                entry.goal(route.title, route.storyBeat)
                canvas.addSubview(entry)
                banner = entry
                entry.after(2) { [weak self, weak entry] in
                    if self?.banner === entry { self?.removeBanner() }
                }
            }
            game.refreshAccess()
        } else {
            let destination: Venue? = {
                if case .transition(let id) = page { return stages.first { $0.id == id }?.venue }
                return nil
            }()
            game.sound.story(page, next: destination)
            let scene = Postcard(
                size: canvas.bounds.size, page: page, next: destination, reduced: reduced, still: tour)
            scene.onEvent = { [weak self, weak scene] event in
                guard let self, let scene, self.catalogue.scene === scene else { return }
                self.receive(event)
            }
            scene.playCue = { [weak self] name in self?.game.sound.cue(name) }
            canvas.presentScene(scene)
            if [.map, .menu, .settings].contains(page) { addControls(page, focus: focus) }
        }
        setRunning(active)
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }
    private func showPass() {
        storeGate = true
        setRunning(active)
        let page = RideCard(frame: view.bounds)
        page.line("The full journey")
        page.line(
            "Unlock the remaining 40 stops with one purchase. Your lanterns stay with you.", size: 15,
            detail: true)
        let buy = store.price.map { "Unlock for " + $0 } ?? "Unlock full journey"
        page.action(buy, "ticket.fill", primary: true) { [weak self] in self?.store.request(restore: false) }
        page.action("Restore purchases", "arrow.clockwise") { [weak self] in
            self?.store.request(restore: true)
        }
        page.action("Back to map", "map") { [weak self] in self?.backToMap() }
        show(page)
    }
    private func notice(_ text: String) {
        let alert = UIAlertController(title: "The full journey", message: text, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    private func finish(id: Int, happy: Int) {
        guard journey.screen == .stage(id), !showingResult,
            journey.send(
                .finish(happyTicks: happy, elapsed: game.bus.tick, swaps: game.bus.metrics.committed))
        else { return }
        saveJourney()
        game.clearCheckpoint()
        let replay = journey.screen == .map
        showingResult = true
        setRunning(active)
        radio.removeFromSuperview()
        ticket.removeFromSuperview()
        hurry.removeFromSuperview()
        removeBanner()
        presentResult(replay: replay, id: id)
    }
    func previewResult() {
        guard tour else { return }
        showingResult = true
        radio.removeFromSuperview()
        ticket.removeFromSuperview()
        setRunning(active)
        presentResult(replay: false, id: game.bus.stage.id)
    }
    private func presentResult(replay: Bool, id: Int) {
        let page = RideCard(frame: view.bounds)
        page.line(game.bus.stage.title)
        page.lanterns(journey.lastAward)
        page.line("Journey total  ·  \(journey.totalLanterns) / 144", size: 16, detail: true)
        page.line("Tap to continue", size: 14, detail: true)
        show(page)
        if tour { return }
        page.after(3, skippable: true) { [weak self] in
            guard let self else { return }
            if replay { self.presentPage(.map, focus: id) } else { self.nextStop() }
        }
    }
    private func nextStop() {
        let page = RideCard(frame: view.bounds)
        page.line("Ready to roll?")
        let next = { [weak self] in
            guard let self else { return }
            self.presentPage(self.journey.screen)
        }
        page.action("Next stop", "arrow.right", primary: true, work: next)
        page.action("Map", "map") { [weak self] in self?.backToMap() }
        show(page)
        page.after(4, then: next)
    }
    func checkpoint() {
        guard inRoom, storyFlow, !tour, !game.awaitingAdvance else { return }
        game.snapshot()
        game.saveProgress()
    }
    @objc private func toggleRadio() {
        var options = journey.preferences
        let enabled = !options.sound
        options.sound = enabled
        options.music = enabled
        receive(.change(options))
        radio.removeFromSuperview()
        catalogue.accessibilityElements = nil
    }
    @objc func openPause() {
        guard inRoom, !paused, !showingResult, !game.awaitingAdvance else { return }
        removeBanner()
        paused = true
        setRunning(active)
        checkpoint()
        let page = RideCard(frame: view.bounds)
        page.line("Journey paused")
        page.action("Resume", "play.fill", primary: true) { [weak self] in self?.resumeRide() }
        if game.preferences.hints && !RideRules.allContent(game.bus) {
            page.action("Show a hint", "lightbulb.fill") { [weak self] in
                self?.game.requestHint()
                self?.resumeRide()
            }
        }
        page.action("Map", "map") { [weak self] in self?.backToMap() }
        page.action("Settings", "gearshape") { [weak self] in
            guard let self else { return }
            self.removeCard()
            self.addControls(.settings)
            self.controls?.backgroundColor = RideCard.ink.withAlphaComponent(0.96)
        }
        show(page)
    }
    func resumeRide() {
        controls?.removeFromSuperview()
        controls = nil
        removeCard()
        paused = false
        setRunning(active)
        game.refreshAccess()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }
    private func backToMap() {
        continueRide = false
        if !storyFlow && !tour {
            storyFlow = true
            if journey.screen == .opening { journey.send(.skip) }
            if journey.screen == .menu { journey.send(.journey) }
            game.onFinish = { [weak self] id, happy in self?.finish(id: id, happy: happy) }
            store.start()
        }
        if journey.screen != .map { journey.send(.showMap) }
        saveJourney()
        presentPage(.map, focus: game.bus.stage.id)
    }
    var ticketIsVisible: Bool {
        guard ticket.superview === view, !ticket.isHidden, ticket.alpha > 0.5, ticket.isEnabled,
            ticket.frame.width >= 44, ticket.frame.height >= 44
        else { return false }
        let center = CGPoint(x: ticket.frame.midX, y: ticket.frame.midY)
        return view.bounds.inset(by: view.safeAreaInsets).contains(ticket.frame)
            && view.hitTest(center, with: nil) === ticket
    }
    private var interactive: Bool { inRoom && !paused && !showingResult && !settingsOpen && rotate == nil }
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool { interactive }
    @objc private func undoRide() { if interactive { game.undo() } }
    @objc private func pinchRide(_ zoom: UIPinchGestureRecognizer) { if interactive { game.pinch(zoom) } }
    @objc private func speedUp() { if interactive { game.speed(true) } }
    @objc private func slowDown() { game.speed(false) }
    override func accessibilityPerformEscape() -> Bool {
        if storeGate || showingResult { backToMap(); return true }
        if paused { resumeRide(); return true }
        if inRoom { openPause(); return true }
        if journey.screen == .map || journey.screen == .settings { receive(.back); return true }
        return false
    }
    func setRunning(_ enabled: Bool) {
        active = enabled
        let playing = enabled && !settingsOpen && !paused && !showingResult && !storeGate && rotate == nil
        (viewIfLoaded as? SKView)?.isPaused = !playing
        guard launched else { return }
        game.running(playing && inRoom)
        if playing || (enabled && showingResult && rotate == nil) {
            game.sound.start()
        } else {
            game.sound.pause()
        }
    }
    func resumeLab() {
        settingsOpen = false
        setRunning(active)
    }
}
