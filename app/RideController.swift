import UIKit
import SpriteKit
import os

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
    private(set) var banner: RideCard?
    private var readingChanges = ReadingChanges()
    let note = RideNote()
    let completionTicket = CompletionTicket()
    let arrival = ArrivalTicket(frame: .zero)
    var tourArrival = false
    let frameAudit = FrameAudit()
    let riderMarkers = RiderMarkers()
    private let journal = DailyJournal()
    private var daily: StageDefinition?
    private var commuter: CommuterRoute?
    private var boarding = false
    private var sideTrip: Bool { commuter != nil || daily != nil }
    private let clocks = OSLog(subsystem: "ai.foxforgestudio.seats", category: .pointsOfInterest)
    private var showingNotice = false
    private var paused = false
    private var showingResult = false
    private var storeGate = false
    private var continueRide = false
    private var testingNavigation = false
    private var discard = DiscardConfirmation()
    private var crossingBack: UIButton?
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
        let canvas = frameAudit.canvas()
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
            self.hurry.isHidden =
                !available || (self.tour && !self.tourArrival && !self.arguments.contains("-qaFrames"))
            self.catalogue.accessibilityElements = nil
        }
        game.onEntrySkipped = { [weak self] in self?.dismissEntry() }
        note.onRider = { [weak self] rider in
            guard let self, self.interactive, !self.game.isManipulating else { return }
            if self.game.entryHeld { self.dismissEntry() }
            self.game.selectFromList(rider)
        }
        note.onUndo = { [weak self] in self?.undoRide() }
        note.onHint = { [weak self] in
            guard let self, self.interactive else { return }
            if self.game.entryHeld { self.dismissEntry() }
            self.game.requestHint()
        }
        game.onWorse = { [weak self] _ in self?.note.showWorse() }
        game.onChain = { [weak self] count in
            guard let self, !self.tour, self.journal.albumEnabled else { return }
            self.journal.recordChain(count, in: self.game.bus)
        }
        game.onReading = { [weak self] reading, reduced in
            guard let self, self.inRoom else { return }
            let game = self.game
            let hints = game.preferences.hints && !RideRules.allContent(game.bus)
            let canUndo = game.canUndo
            let dragging = game.isManipulating
            let clock = game.rushClock
            let stamps = game.masteryStamps
            let edits = self.readingChanges.consume(
                reading, in: game.bus, reduced: reduced, dragging: dragging, hints: hints,
                canUndo: canUndo, needsPeekRefresh: self.note.needsPeekRefresh, clock: clock,
                mastery: stamps)
            if edits.contains(.note) {
                let noteSpan = ClarityTiming.begin("Rule note")
                if edits.contains(.tools) {
                    self.note.setTools(hints: hints, canUndo: canUndo)
                }
                self.note.update(reading, reduced: reduced, room: game.bus, dragging: dragging)
                noteSpan.end()
            }
            if !edits.isDisjoint(with: [.clock, .stamps, .ticket]) {
                let ticketSpan = ClarityTiming.begin("Ticket")
                if edits.contains(.clock) { self.completionTicket.rushClock = clock }
                if edits.contains(.stamps) { self.completionTicket.mastery = stamps }
                if edits.contains(.ticket) {
                    self.completionTicket.update(reading, reduced: reduced, room: game.bus)
                }
                ticketSpan.end()
            }
            guard self.commuter == nil else { return }
            self.arrival.show(
                game.bus, settled: game.settledTicks, reduced: reduced,
                guided: game.bus.stage.isTutorial && game.preferences.hints && BuildOptions.lessons)
            if !self.tour && self.journal.enabled { self.journal.observe(self.game.bus) }
            if self.storyFlow && !self.tour && self.daily == nil && BuildOptions.story {
                let speakers = StoryLedger.observe(self.game.bus)
                if !speakers.isEmpty { self.game.vignette(speakers) }
            }
        }
        completionTicket.onStamp = { [weak self] in
            self?.game.sound.cue("stamp")
            self?.game.stampTicket()
        }
        #if DEBUG
            frameAudit.install(on: self)
        #endif
        store.change = { [weak self] in
            guard let self else { return }
            self.controls?.unlocked = self.store.entitlement.grantsAccess
            if self.storeGate {
                self.card?.updateTicketPrice(self.store.price)
                self.openPaidStopIfReady()
            }
        }
        store.message = { [weak self] message in
            guard let self, !self.inRoom, self.storeGate || self.journey.screen == .settings else { return }
            self.notice(message)
        }
        #if DEBUG
            installLab()
        #endif
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard view.bounds.height > 0, view.bounds.width > 0 else { return }
        guard
            view.bounds.width > view.bounds.height
                || (traitCollection.userInterfaceIdiom == .pad && view.bounds.width >= 320)
        else {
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
        crossingBack?.frame = ticket.frame
        hurry.frame = CGRect(x: safe.maxX - 138, y: safe.minY + 3, width: 132, height: 48)
        radio.frame = CGRect(x: safe.maxX - 64, y: safe.minY + 3, width: 58, height: 48)
        if inRoom { placeInMargins() }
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
        let direct = ["-classic", "-demo", "-replayLast", "-stage", "-qaReplay", "-directRide"]
        #if DEBUG
            storyFlow = !direct.contains(where: arguments.contains) && !stages.isEmpty
        #else
            storyFlow = !game.isolated && !stages.isEmpty
        #endif
        if storyFlow {
            store.start()
            game.onFinish = { [weak self] id, happy in self?.finish(id: id, happy: happy) }
            if reset.pending {
                finishReset()
                return
            }
            if journey.hasSave && !arguments.contains("-opening") { journey.send(.skip) }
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
        os_signpost(.begin, log: clocks, name: "Journey write")
        defer { os_signpost(.end, log: clocks, name: "Journey write") }
        do {
            try journey.encoded().write(to: progressFile, options: .atomic)
        } catch {
            print("Could not save journey", error)
        }
    }
    private func receive(_ event: FlowEvent, replacing: Bool = false) {
        guard !tour || testingNavigation else { return }
        if case .play(let id) = event, !replacing, let saved = RideSession.savedStageID,
            journey.unlocked(saved),
            !EngagementPolicy.requiresPass(
                for: id, daily: daily != nil, tour: tour, storyFlow: storyFlow,
                entitlement: store.entitlement, inRoom: inRoom)
        {
            let page = RideCard(frame: view.bounds)
            discard.ask()
            page.line(saved == id ? "Restart this stop?" : "Replace your paused ride?")
            page.action("Keep playing", "play.fill", primary: true) { [weak self] in
                guard let self else { return }
                self.discard.keep()
                self.removeCard()
                self.continueRide = true
                self.receive(.play(saved), replacing: true)
            }
            page.action(saved == id ? "Restart" : "Start selected stop", "arrow.counterclockwise") {
                [weak self] in
                guard let self, self.discard.confirm() else { return }
                self.continueRide = false
                self.receive(event, replacing: true)
            }
            show(page)
            return
        }
        var choice = event
        if event == .resume, let saved = RideSession.savedStageID, journey.unlocked(saved) {
            choice = .play(saved)
            continueRide = true
        }
        if case .change = choice, paused, sideTrip {
            // Optional rides leave the journey on its menu. Apply preferences
            // through that menu without opening a campaign stop or replacing it.
            var settings = journey
            guard settings.send(.settings), settings.send(choice), settings.send(.back) else { return }
            journey = settings
        } else {
            guard journey.send(choice) else { return }
        }
        saveJourney()
        if case .change = event {
            game.sound.configure(sound: journey.preferences.sound, music: journey.preferences.music)
            game.preferences = journey.preferences
            return
        }
        presentPage(journey.screen)
    }
    private var windowPlan: PlayWindow {
        PlayWindow(
            safe: view.bounds.inset(by: view.safeAreaInsets),
            tablet: traitCollection.userInterfaceIdiom == .pad)
    }

    private var entryRect: CGRect {
        let top = windowPlan.top
        let width = min(480, max(1, top.width - 204))
        return CGRect(x: top.midX - width / 2 - 26, y: top.minY, width: width, height: min(54, top.height))
    }

    private func placeInMargins() {
        let plan = windowPlan
        note.place(in: plan)
        completionTicket.place(in: plan)
        arrival.place(in: plan)
        banner?.frame = entryRect
    }

    func dismissEntry() {
        banner?.removeFromSuperview()
        banner = nil
        game.cabin.skipEstablishing()
        game.entryHeld = false
    }

    private func beginEntry(glide: Bool) {
        dismissEntry()
        game.entryHeld = true
        let route = game.bus.stage
        let entry = RideCard(frame: entryRect, banner: true)
        entry.accessibilityIdentifier = "journey.entry"
        entry.goal(route.title)
        view.addSubview(entry)
        banner = entry
        if glide { game.cabin.establish(reduced: false) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.12) { [weak self, weak entry] in
            guard let self, let entry, self.banner === entry else { return }
            self.dismissEntry()
        }
    }

    func qaEntry() {
        if tour && inRoom { beginEntry(glide: false) }
    }

    private func removeCard() { card?.removeFromSuperview(); card = nil }
    private func show(_ page: RideCard) {
        removeCard()
        view.accessibilityElements = nil
        view.addSubview(page)
        card = page
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private var reset: JourneyReset {
        JourneyReset(progress: progressFile, paused: RideSession.snapshotURL, defaults: .standard)
    }

    private func confirmBeginning() {
        guard journey.screen == .menu, journey.hasSave, !inRoom, card == nil else { return }
        discard.ask()
        let page = RideCard(frame: view.bounds)
        page.accessibilityIdentifier = "journey.reset.confirm"
        page.line("Start from the beginning?")
        page.line("This clears your stops, lanterns, stickers and postcards.", size: 16, detail: true)
        page.line("Your Full Journey purchase and settings stay.", size: 16, detail: true)
        page.action("Keep my progress", "chevron.backward", primary: true) { [weak self] in
            self?.discard.keep()
            self?.removeCard()
        }
        let erase = page.action("Start over", "trash") { [weak self] in self?.startFromBeginning() }
        erase.configuration?.baseBackgroundColor = UIColor(red: 0.63, green: 0.15, blue: 0.12, alpha: 1)
        erase.accessibilityIdentifier = "journey.reset.erase"
        show(page)
    }

    private func startFromBeginning() {
        guard !tour, journey.screen == .menu, !inRoom, discard.confirm() else { return }
        var clean = journey
        clean.resetProgress()
        do {
            try reset.prepare(clean.encoded())
        } catch {
            let page = RideCard(frame: view.bounds)
            page.line("Your progress is unchanged.")
            page.line("Could not save the new journey.", size: 16, detail: true)
            page.action("Back to menu", "chevron.backward", primary: true) { [weak self] in
                self?.removeCard()
            }
            show(page)
            return
        }
        finishReset()
    }

    private func finishReset() {
        guard !tour else { return }
        do {
            let bytes = try reset.finish()
            journey = Journey.load(bytes, validatedStages: stages)
            journey.resetProgress()
            StoryLedger.resetProgress()
            journal.resetProgress()
            continueRide = false
            presentPage(.menu)
        } catch {
            // Never expose a partially reset journey. The marker also survives relaunch.
            let page = RideCard(frame: view.bounds)
            page.line("Could not finish the reset.")
            page.line("Check available storage and try again.", size: 16, detail: true)
            page.action("Try again", "arrow.clockwise", primary: true) { [weak self] in self?.finishReset() }
            show(page)
        }
    }

    #if targetEnvironment(simulator)
        func qaFreshMenu() {
            guard tour else { return }
            let original = journey
            journey.resetProgress()
            presentPage(.menu)
            journey = original
        }

        @discardableResult
        func qaSavedMenu(confirm: Bool) -> Bool {
            guard tour else { return false }
            let original = journey
            defer { journey = original }
            if !journey.hasSave || journey.screen != .menu {
                journey = Journey(validatedStages: stages)
                guard journey.send(.skip), journey.send(.showMap), journey.send(.back) else { return false }
            }
            presentPage(.menu)
            guard let controls else { return false }
            controls.setNeedsLayout()
            controls.layoutIfNeeded()
            guard controls.verifySavedMenu(),
                let button = controls.subviews.compactMap({ $0 as? UIButton }).first(where: {
                    $0.accessibilityIdentifier == "journey.beginning"
                })
            else { return false }
            if confirm {
                button.sendActions(for: .touchUpInside)
                return card?.accessibilityIdentifier == "journey.reset.confirm"
            }
            return card == nil
        }
    #endif

    private func addControls(_ page: AppScreen, focus: Int? = nil) {
        let pausedStop = page == .menu && journey.hasSave && !tour ? RideSession.savedStageID : nil
        let overlay = StoryControls(
            frame: view.bounds, page: page, journey: journey, stages: stages, focus: focus,
            pausedStop: pausedStop)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.unlocked = store.entitlement.grantsAccess
        if page == .menu {
            overlay.requestReset = { [weak self] in self?.confirmBeginning() }
            overlay.commuter = { [weak self] in
                guard let self, !self.boarding, !self.inRoom else { return }
                CommuterMenu.present(from: self)
            }
        }
        if journal.enabled && page == .menu {
            overlay.daily = { [weak self] in
                guard let self else { return }
                self.journal.present(from: self) { [weak self] route in
                    guard let self else { return }
                    self.daily = route
                    self.presentPage(.stage(route.id))
                }
            }
        }
        if store.entitlement.showsStore && !tour && !inRoom {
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
    func presentPage(_ page: AppScreen, focus: Int? = nil, tourBook: StoryBook? = nil) {
        let canvas = catalogue
        discard.keep()
        crossingBack?.removeFromSuperview()
        crossingBack = nil
        controls?.removeFromSuperview()
        controls = nil
        dismissEntry()
        removeCard()
        riderMarkers.remove()
        note.removeFromSuperview()
        completionTicket.removeFromSuperview()
        arrival.removeFromSuperview()
        arrival.reset()
        radio.removeFromSuperview()
        ticket.removeFromSuperview()
        hurry.removeFromSuperview()
        canvas.accessibilityElements = nil
        boarding = false
        showingResult = false
        paused = false
        storeGate = false
        inRoom = false
        let options = journey.preferences
        let reduced = options.reduced || UIAccessibility.isReduceMotionEnabled
        game.preferences = options
        game.sound.configure(sound: options.sound, music: options.music)
        if case .stage(let id) = page {
            let route = commuter?.stage ?? daily ?? stages.first { $0.id == id } ?? .legacy
            let isolated = tour || arguments.contains("-qaReplay") || sideTrip
            if commuter == nil
                && EngagementPolicy.requiresPass(
                    for: route.id, daily: daily != nil, tour: tour, storyFlow: storyFlow,
                    entitlement: store.entitlement, inRoom: inRoom)
            {
                showPass()
                return
            }
            inRoom = true
            readingChanges = ReadingChanges()
            hurry.isHidden = true
            game.size = canvas.bounds.size
            completionTicket.mastery = []
            // reset() flushes the previous replay. A side trip can share
            // a campaign stage ID, so keep both sides of that boundary isolated.
            game.isolated = game.isolated || isolated
            game.reset(
                seed: commuter?.seed ?? 227, guarded: false, stage: route,
                systemic: commuter != nil || !arguments.contains("-visualOnly"))
            game.isolated = isolated
            if case .rush(let wave) = commuter { game.beginRush(wave) }
            completionTicket.rushClock = game.rushClock
            let restored = !sideTrip && continueRide && game.restorePausedRide()
            continueRide = false
            if canvas.scene !== game { canvas.presentScene(game) }
            game.cabin.layout(canvas.bounds.size)
            riderMarkers.install(in: canvas, cabin: game.cabin)
            canvas.addSubview(note)
            canvas.addSubview(completionTicket)
            canvas.addSubview(arrival)
            placeInMargins()
            note.prepareDetails(game.bus)
            note.layoutIfNeeded()
            completionTicket.layoutIfNeeded()
            completionTicket.prepareCounts()
            canvas.addSubview(ticket)
            canvas.addSubview(hurry)
            if frameAudit.enabled && route.isTutorial { canvas.addSubview(radio) }
            if route.isTutorial && storyFlow && !tour && game.sound.outputIsZero
                && !UserDefaults.standard.bool(forKey: JourneyReset.radio)
            {
                radio.accessibilityLabel = options.sound ? "Turn radio off" : "Turn radio on"
                canvas.addSubview(radio)
                UserDefaults.standard.set(true, forKey: JourneyReset.radio)
            }
            if storyFlow && (!tour || testingNavigation) && !restored { beginEntry(glide: !reduced) }
            game.refreshAccess()
        } else {
            commuter = nil
            let destination: Venue? = {
                if case .transition(let id) = page { return stages.first { $0.id == id }?.venue }
                return nil
            }()
            game.sound.story(page, next: destination)
            let scene = Postcard(
                size: canvas.bounds.size, page: page, next: destination, reduced: reduced, still: tour)
            #if targetEnvironment(simulator)
                if tour { scene.tourBook = tourBook }
            #endif
            scene.lanternsByVenue = Venue.allCases.map { venue in
                self.stages.filter { $0.venue == venue }.reduce(0) { $0 + self.journey.lanterns(for: $1.id) }
            }
            scene.onEvent = { [weak self, weak scene] event in
                guard let self, let scene, self.catalogue.scene === scene else { return }
                self.receive(event)
            }
            scene.playCue = { [weak self] name in self?.game.sound.cue(name) }
            canvas.presentScene(scene)
            if case .transition = page {
                let back = UIButton(type: .system)
                back.frame = ticket.frame
                back.accessibilityLabel = "Back to map"
                back.accessibilityIdentifier = "postcard.back"
                back.setImage(UIImage(systemName: "chevron.left"), for: .normal)
                back.tintColor = Art.ivory
                back.backgroundColor = RideCard.ink.withAlphaComponent(0.92)
                back.layer.cornerRadius = 19
                back.addAction(UIAction { [weak self] _ in self?.receive(.back) }, for: .touchUpInside)
                canvas.addSubview(back)
                crossingBack = back
            }
            if [.map, .menu, .settings].contains(page) { addControls(page, focus: focus) }
        }
        setRunning(active)
        if UIAccessibility.isVoiceOverRunning {
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }
    private func openPaidStopIfReady() {
        guard storeGate, store.entitlement.grantsAccess, !store.busy, !showingNotice else { return }
        presentPage(journey.screen)
    }
    private func showPass() {
        storeGate = true
        setRunning(active)
        if catalogue.scene === game { catalogue.presentScene(nil) }
        let page = RideCard(frame: view.bounds)
        page.installTicket(
            price: store.price,
            buy: { [weak self] in self?.store.request(restore: false) },
            restore: { [weak self] in self?.store.request(restore: true) },
            back: { [weak self] in self?.backToMap() })
        show(page)
    }
    private func notice(_ text: String) {
        showingNotice = true
        setRunning(active)
        let alert = UIAlertController(title: "The full journey", message: text, preferredStyle: .alert)
        alert.addAction(
            UIAlertAction(title: "OK", style: .default) { [weak self] _ in
                guard let self else { return }
                self.showingNotice = false
                self.openPaidStopIfReady()
                self.setRunning(self.active)
            })
        present(alert, animated: true)
    }
    private func finish(id: Int, happy: Int) {
        guard !showingResult else { return }
        completionTicket.mastery = game.masteryStamps
        if let commuter {
            finishCommuter(commuter)
            return
        }
        if let daily {
            showingResult = true
            setRunning(active)
            journal.recordMastery(game.masteryStamps, in: game.bus)
            journal.result(from: self, stage: daily, room: game.bus, show: show) { [weak self] in
                self?.daily = nil
                self?.presentPage(.menu)
            }
            return
        }
        journey.recordFirstHappy(game.firstHappyTick)
        guard journey.screen == .stage(id),
            journey.send(
                .finish(happyTicks: happy, elapsed: game.bus.tick, swaps: game.bus.metrics.committed))
        else { return }
        journal.recordMastery(game.masteryStamps, in: game.bus)
        if journey.lastAward == 3 && journal.albumEnabled { journal.awardGold(game.bus.stage) }
        saveJourney()
        game.clearCheckpoint()
        let replay = journey.screen == .map
        showingResult = true
        setRunning(active)
        radio.removeFromSuperview()
        ticket.removeFromSuperview()
        hurry.removeFromSuperview()
        dismissEntry()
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
        page.lanterns(journey.lastAward, stamps: completionTicket.mastery)
        page.line(MoveReceipt(game.bus).completion, size: 13, detail: true)
        page.line("Journey total  ·  \(journey.totalLanterns) / 144", size: 16, detail: true)
        page.festivalGoal()
        let ending = id == stages.last?.id
        let destination = stages.first { $0.id == id + 1 }
        if !replay || (destination != nil && journey.unlocked(id + 1)) {
            let icons = ["bus.fill", "cup.and.saucer.fill", "film", "heart.fill", "ferry.fill", "music.note"]
            let index = destination.flatMap { Venue.allCases.firstIndex(of: $0.venue) } ?? 5
            let next = page.action(ending ? "See the ending" : "Next stop", icons[index], primary: true) {
                [weak self] in
                guard let self, !self.tour || self.testingNavigation else { return }
                if self.journey.screen == .map {
                    self.receive(.play(id + 1))
                } else {
                    self.presentPage(self.journey.screen)
                }
            }
            if !ending {
                page.inviteNext(next, destination: destination?.title, reduced: journey.preferences.reduced)
            }
        }
        page.action("Map", "map") { [weak self] in self?.backToMap() }
        show(page)
    }
    func checkpoint() {
        guard !sideTrip, inRoom, storyFlow, !tour, !game.awaitingAdvance else { return }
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
        dismissEntry()
        paused = true
        setRunning(active)
        checkpoint()
        let page = RideCard(frame: view.bounds)
        let run = game.rushClock != nil
        page.line(run ? "Rush paused" : "Journey paused")
        page.action("Resume", "play.fill", primary: true) { [weak self] in self?.resumeRide() }
        page.action(run ? "Restart run" : "Restart stop", "arrow.counterclockwise") { [weak self] in
            guard let self else { return }
            self.discard.ask()
            let confirm = RideCard(frame: self.view.bounds)
            confirm.line(run ? "Restart from the first wave?" : "Restart this stop?")
            confirm.action("Keep playing", "play.fill", primary: true) { [weak self] in
                self?.resumeRide()
            }
            confirm.action("Restart", "arrow.counterclockwise") { [weak self] in
                guard let self, self.paused, self.discard.confirm() else { return }
                if let commuter = self.commuter {
                    self.prepare(commuter.restart)
                    return
                }
                let id = self.game.bus.stage.id
                if !EngagementPolicy.requiresPass(
                    for: id, daily: self.daily != nil, tour: self.tour, storyFlow: self.storyFlow,
                    entitlement: self.store.entitlement, inRoom: false)
                {
                    self.game.clearCheckpoint()
                }
                self.continueRide = false
                self.presentPage(.stage(id))
            }
            self.show(confirm)
        }
        page.action(sideTrip ? "Menu" : "Map", sideTrip ? "house" : "map") { [weak self] in
            self?.backToMap()
        }
        page.action("Settings", "gearshape") { [weak self] in
            guard let self else { return }
            self.removeCard()
            self.addControls(.settings)
            self.controls?.backgroundColor = RideCard.ink.withAlphaComponent(0.96)
        }
        show(page)
    }
    func resumeRide() {
        discard.keep()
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
        if sideTrip || boarding {
            daily = nil
            presentPage(.menu)
            return
        }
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
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let target = touch.view, !(target is UIControl) else { return false }
        return ![note, completionTicket, ticket, hurry, radio].contains {
            target === $0 || target.isDescendant(of: $0)
        }
    }
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if game.entryHeld { dismissEntry() }
        return interactive
    }
    @objc private func undoRide() { if interactive { game.undo() } }
    @objc private func pinchRide(_ zoom: UIPinchGestureRecognizer) { if interactive { game.pinch(zoom) } }
    @objc private func speedUp() { if interactive { game.speed(true) } }
    @objc private func slowDown() { game.speed(false) }
    override func accessibilityPerformEscape() -> Bool {
        if storeGate || showingResult || boarding { backToMap(); return true }
        if paused { resumeRide(); return true }
        if discard.pending {
            discard.keep()
            removeCard()
            return true
        }
        if case .transition = journey.screen { receive(.back); return true }
        if inRoom { openPause(); return true }
        if journey.screen == .map || journey.screen == .settings { receive(.back); return true }
        return false
    }
    func setRunning(_ enabled: Bool) {
        active = enabled
        let playing =
            enabled && !settingsOpen && !paused && !showingResult && !storeGate && !showingNotice && !boarding
            && rotate == nil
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

extension RideController {
    private static let proofs = DispatchQueue(label: "SeatSwarm.commuter", qos: .userInitiated)

    func canPlay(_ venue: Venue) -> Bool {
        CommuterChoice.available(
            venue, busCleared: journey.lanterns(for: 8) > 0, entitlement: store.entitlement)
    }

    func bestWave(in venue: Venue) -> Int {
        journal.bestWave(in: venue)
    }

    func startRush(_ venue: Venue) {
        guard !inRoom else { return }
        prepare(.rush(venue, seed: RushSeed(UInt64.random(in: .min ... .max)), index: 1))
    }

    func startRemix(_ venue: Venue) {
        guard !inRoom else { return }
        prepare(.remix(venue))
    }

    private func prepare(_ choice: CommuterChoice) {
        guard storyFlow, !tour, !boarding, !storeGate, daily == nil, journey.screen == .menu,
            !inRoom || paused || showingResult
        else { return }
        guard canPlay(choice.venue) else { presentPage(.menu); return }
        boarding = true
        setRunning(active)
        let page = RideCard(frame: view.bounds)
        page.line("Finding seats")
        page.action("Menu", "house") { [weak self] in self?.backToMap() }
        show(page)
        let catalog = stages
        Self.proofs.async { [weak self, weak page] in
            let verified = choice.verified(in: catalog)
            DispatchQueue.main.async { [weak self, weak page] in
                // A cancelled request must never replace a newer selection,
                // even when both requests use the same venue and seed.
                guard let self, let page, self.boarding, self.card === page else { return }
                guard self.canPlay(choice.venue) else { self.backToMap(); return }
                guard let verified else {
                    let message = RideCard(frame: self.view.bounds)
                    message.line("Couldn’t open this ride")
                    message.action("Menu", "house") { [weak self] in self?.backToMap() }
                    self.show(message)
                    return
                }
                self.continueRide = false
                self.commuter = verified
                self.presentPage(.stage(verified.stage.id))
            }
        }
    }

    private func finishCommuter(_ route: CommuterRoute) {
        showingResult = true
        setRunning(active)
        let page = RideCard(frame: view.bounds)
        switch route {
        case .rush(let wave):
            let next = route.nextWave(after: game.bus)
            if next != nil { journal.recordRush(wave.index, in: wave.venue) }
            let best = bestWave(in: wave.venue)
            page.line(next == nil ? "Rush complete" : "Wave cleared")
            page.line(wave.resultLine(cleared: next != nil, best: best), size: 16, detail: true)
            if let next {
                page.action("Next wave", "arrow.right", primary: true) { [weak self] in
                    self?.prepare(next)
                }
            } else {
                page.action("Try again", "arrow.counterclockwise", primary: true) { [weak self] in
                    self?.prepare(route.restart)
                }
            }
        case .remix(let remix):
            let stamps = game.masteryStamps
            journal.recordMastery(stamps, in: game.bus)
            page.line(remix.rule.title)
            if stamps.contains(.remix) {
                page.mastery(stamps)
                page.line(MoveReceipt(game.bus).spoken, size: 16, detail: true)
            } else {
                page.line(remix.rule.instruction, size: 16, detail: true)
            }
            page.action("Play again", "arrow.counterclockwise", primary: true) { [weak self] in
                self?.prepare(route.restart)
            }
        }
        page.action("Menu", "house") { [weak self] in self?.backToMap() }
        show(page)
    }
}

#if DEBUG
    extension RideController {
        /// The production session owns the clock independently of the undo trace.
        /// Use a separate session so the simulator never writes a player's score.
        private func qaRushClock(_ wave: RushWave) -> Bool {
            let run = RideSession()
            run.start(wave.stage, seed: wave.seed.rawValue, tuning: Tuning(), guarded: false, systemic: true)
            run.beginRush(wave)
            let opening = run.state
            guard let rider = wave.witness.first?.mover,
                let seat = wave.stage.graph.ids.first(where: { target in
                    opening.projected(rider, to: target)?.happy == false
                })
            else { return false }
            func tick(_ events: [InputEvent] = []) {
                run.dispatch(events)
                run.consumeRushTick()
            }
            let drop = InputEvent.drop(rider, seat)
            var commands = [Command(tick: 1, event: drop)]
            tick([drop])
            for _ in 0..<Ride.animTicks { tick() }
            guard !run.finished, let spent = run.rushClock, spent.remainingTicks > 1,
                run.undo(&commands), commands.isEmpty, run.state.hash == opening.hash, run.undos == 1,
                run.rushClock == spent
            else { return false }
            for _ in 1..<spent.remainingTicks { tick() }
            guard !run.finished, run.rushClock?.remainingTicks == 1 else { return false }
            run.dispatch([])
            run.grant(.calming)
            run.consumeRushTick()
            guard !run.finished, run.rushClock?.remainingTicks == RippleBonus.calming.graceTicks else {
                return false
            }
            for _ in 0..<RippleBonus.calming.graceTicks { tick() }
            return run.finished && !run.state.ended && !run.state.happy && run.invariantViolations == 0
        }

        /// Drive the same UIKit targets a player uses, in an isolated in-memory journey.
        func qaNavigation() async throws {
            enum Failure: Error { case missing(String), checkpoint, back, next }
            guard tour && game.isolated else { throw Failure.checkpoint }
            func press(_ title: String) throws {
                func find(_ view: UIView) -> UIButton? {
                    if let key = view as? UIButton, key.configuration?.title == title { return key }
                    for item in view.subviews {
                        if let hit = find(item) { return hit }
                    }
                    return nil
                }
                guard let card, let key = find(card) else { throw Failure.missing(title) }
                key.sendActions(for: .touchUpInside)
            }
            let original = journey
            defer {
                journey = original
                testingNavigation = false
            }
            testingNavigation = true
            journey = Journey(validatedStages: stages)
            guard journey.send(.skip) else { throw Failure.next }
            presentPage(journey.screen)
            dismissEntry()
            openPause()
            let before = game.bus.hash
            try press("Restart stop")
            guard game.bus.hash == before, paused, discard.pending else { throw Failure.checkpoint }
            try press("Keep playing")
            guard !paused, game.bus.hash == before, !discard.pending else { throw Failure.checkpoint }
            openPause()
            try press("Restart stop")
            try press("Restart")
            guard !paused, !discard.pending, game.bus.tick == 0 else { throw Failure.checkpoint }
            dismissEntry()
            let one = stages[0]
            guard journey.send(.finish(happyTicks: one.duration, elapsed: one.duration, swaps: 1))
            else { throw Failure.next }
            previewResult()
            let start = ProcessInfo.processInfo.systemUptime
            try press("Next stop")
            while game.entryHeld && ProcessInfo.processInfo.systemUptime - start <= 3 {
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            let time = ProcessInfo.processInfo.systemUptime - start
            guard time <= 3, !game.entryHeld, !paused, !showingResult, game.bus.stage.id == stages[1].id,
                !catalogue.isPaused
            else { throw Failure.next }
            for stage in stages[1..<8] {
                guard journey.send(.finish(happyTicks: stage.duration, elapsed: stage.duration, swaps: 2))
                else { throw Failure.back }
            }
            presentPage(journey.screen)
            let count = journey.totalLanterns
            guard let back = crossingBack else { throw Failure.back }
            back.sendActions(for: .touchUpInside)
            guard journey.screen == .map, journey.totalLanterns == count else { throw Failure.back }
            let saved = RideSession.savedStageID
            let progress = try journey.encoded()
            guard journey.send(.back), canPlay(.bus) else { throw Failure.back }
            let rides: [CommuterChoice] = [.rush(.bus, seed: RushSeed(893), index: 1), .remix(.bus)]
            for choice in rides {
                guard let route = choice.verified(in: stages) else { throw Failure.next }
                commuter = route
                presentPage(.stage(route.stage.id))
                guard game.isolated, game.bus.stage.fingerprint == route.stage.fingerprint, !storeGate else {
                    throw Failure.next
                }
                if case .rush(let wave) = route {
                    guard completionTicket.rushClock == wave.clock, qaRushClock(wave) else {
                        throw Failure.checkpoint
                    }
                } else if game.rushClock != nil {
                    throw Failure.checkpoint
                }
                openPause()
                try press("Menu")
                guard !inRoom, !sideTrip, journey.screen == .menu, try journey.encoded() == progress,
                    RideSession.savedStageID == saved
                else { throw Failure.checkpoint }
            }
            let result =
                "Restart keep and confirm passed. Crossing Back preserved \(count) lanterns. Next stop \(time)s."
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            try result.write(
                to: documents.appendingPathComponent("Navigation.txt"), atomically: true, encoding: .utf8)
        }
    }
#endif

#if targetEnvironment(simulator)
    extension RideController {
        func presentTourRoute(_ route: CommuterRoute) {
            guard tour else { return }
            commuter = route
            presentPage(.stage(route.stage.id))
        }
    }
#endif

// Simulator QA only. Keep the input sequence pinned to ci/OSTRush.swift.
// Swift controls the input stream. SpriteKit and the production audio queue own the clocks.
#if targetEnvironment(simulator)
    extension RideController {
        func profileSoundtrack(_ name: String, at folder: URL) {
            Task { @MainActor in
                do {
                    try await self.runSoundtrackProfile(name, at: folder)
                } catch {
                    try? "FAIL \(error)".write(
                        to: folder.appendingPathComponent("TourReady.txt"),
                        atomically: true, encoding: .utf8)
                }
            }
        }

        private func runSoundtrackProfile(_ name: String, at folder: URL) async throws {
            enum Failed: Error { case route, clock, active, move, result, timing }
            guard tour, game.isolated else { throw Failed.route }
            let rush = name == "rush"
            let choice = CommuterChoice.rush(.bus, seed: RushSeed(227), index: 1)
            let route = rush ? choice.verified(in: stages) : nil
            guard let stage = route?.stage ?? stages.first(where: { $0.venue.rawValue == name }) else {
                throw Failed.route
            }
            presentPage(.transition(stage.id))
            await withCheckedContinuation { (ready: CheckedContinuation<Void, Never>) in
                game.sound.afterPreparation { ready.resume() }
            }
            try await Task.sleep(nanoseconds: 1_500_000_000)
            let entry = ClarityTiming.begin("Stage entry")
            commuter = route
            // Match live Rush end conditions without writing a personal best.
            if rush { game.onFinish = { _, _ in } }
            presentPage(.stage(stage.id))
            guard game.isolated, game.bus.stage.fingerprint == stage.fingerprint, game.bus.seed == 227 else {
                throw Failed.route
            }
            game.sound.configure(sound: true, music: true)
            await withCheckedContinuation { (ready: CheckedContinuation<Void, Never>) in
                afterProfileEntry { ready.resume() }
            }
            entry.end()
            guard (game.rushClock != nil) == rush else { throw Failed.clock }
            game.profileClock = []
            var events = [Int]()
            @MainActor func at(_ tick: Int) async throws {
                while game.bus.tick < tick {
                    try await Task.sleep(nanoseconds: 10_000_000)
                }
                guard ClarityTiming.isPlaying else { throw Failed.active }
                events.append(game.bus.tick)
            }

            try await at(60)
            game.sound.cue("cat", mood: .uneasy)
            try await at(180)
            game.sound.cue("hmm")
            try await at(240)
            game.sound.chain(3)
            try await at(360)
            let room = game.bus
            var target: (Species, SeatID)?
            if case .rush(let wave) = route, let move = wave.witness.first {
                target = (move.mover, move.to)
            } else {
                for who in room.stage.cast {
                    guard let from = room.seating.seat(of: who),
                        let to = room.graph.ids.first(where: { seat in
                            if seat != from, case .lands = room.drop(who, on: seat) { return true }
                            return false
                        })
                    else { continue }
                    target = (who, to)
                    break
                }
            }
            guard let (rider, seat) = target else { throw Failed.move }
            game.selectFromList(rider)
            guard game.chooseSpoken(seat) else { throw Failed.move }
            if rush {
                while !game.awaitingAdvance { try await Task.sleep(nanoseconds: 20_000_000) }
                guard game.bus.happy, route?.nextWave(after: game.bus) != nil else { throw Failed.result }
            } else {
                try await at(420)
                game.sound.resolve()
            }
            // Let the real audio loop release the attack and finish the cadence.
            try await Task.sleep(nanoseconds: 2_200_000_000)
            await withCheckedContinuation { (ready: CheckedContinuation<Void, Never>) in
                game.sound.afterPreparation { ready.resume() }
            }
            guard game.bus.metrics.committed == 1, let stamps = game.profileClock else { throw Failed.timing }
            game.profileClock = nil
            struct Trace: Encodable {
                let name: String
                let stage: Int
                let seed: UInt64
                let events: [Int]
                let ticks, committed, remaining: Int
                let solved: Bool
                let stamps: [FrameStamp]
            }
            let trace = Trace(
                name: name, stage: stage.id, seed: game.bus.seed, events: events,
                ticks: game.bus.tick, committed: game.bus.metrics.committed,
                remaining: game.rushClock?.remainingTicks ?? -1, solved: game.bus.happy,
                stamps: stamps)
            try ClarityTiming.export(to: folder)
            try ClarityTiming.exportFrames(to: folder, stamps: stamps.count)
            try JSONEncoder().encode(trace).write(
                to: folder.appendingPathComponent("Profile.json"), options: .atomic)
        }
    }
#endif
