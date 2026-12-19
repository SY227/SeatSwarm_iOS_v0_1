import SpriteKit
import UIKit

// Keep the case order in step with the capture loop in ci/mac-qa.sh.
private enum TourStop: String, CaseIterable {
    case opening, menu, map, settings
    case bus, cafe, theater, wedding, ferry, concert
    case busZ1, busZ2, cafeZ1, cafeZ2, theaterZ1, theaterZ2
    case weddingZ1, weddingZ2, ferryZ1, ferryZ2, concertZ1, concertZ2
    case pause, result, transition, lanternNight, quietRideHome
    #if targetEnvironment(simulator)
        case rush, remix, postcard
        case guideStill, guideDrag, guideLanded, arriving
        case viewLandmark, wrongSide, viewSunlight, viewWater, happy
        case resetConfirm, freshMenu
    #endif

    var zoom: CGFloat {
        if rawValue.hasSuffix("Z1") { return 1.55 }
        if rawValue.hasSuffix("Z2") { return 1.8 }
        return 1
    }
    var venue: Venue? {
        mode?.venue ?? Venue(rawValue: String(rawValue.prefix { $0 != "Z" }))
    }
    var mode: CommuterChoice? {
        #if targetEnvironment(simulator)
            if self == .rush { return .rush(.bus, seed: RushSeed(227), index: 1) }
            if self == .remix { return .remix(.wedding) }
        #endif
        return nil
    }
}

extension RideController {
    /// Run only for an explicit QA launch. The gallery uses temporary progress
    /// and never impersonates a completed campaign in the player's save file.
    func beginTour() {
        guard tour, tourIndex == 0 else { return }
        tourIndex = 1
        game.isolated = true
        game.measuring = true
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        else {
            print("FAIL Missing Documents directory")
            return
        }
        do {
            try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: documents.appendingPathComponent("TourAck.txt"))
            guard let start = stages.first, let next = stages.first(where: { $0.venue == .cafe }) else {
                return failTour("Incomplete stage catalog", documents)
            }
            var preview = Journey(validatedStages: stages)
            guard preview.send(.skip), preview.screen == .stage(start.id) else {
                return failTour("Cannot start the preview", documents)
            }
            for stage in stages.prefix(while: { $0.id < next.id }) {
                guard preview.send(.finish(happyTicks: stage.duration, elapsed: stage.duration, swaps: 1))
                else {
                    return failTour("Cannot prepare the journey map", documents)
                }
            }
            guard preview.send(.skip), preview.send(.back), preview.send(.back),
                preview.current == next.id, preview.screen == .menu
            else {
                return failTour("Cannot restore the preview menu", documents)
            }
            journey = preview
            #if targetEnvironment(simulator)
                let args = ProcessInfo.processInfo.arguments
                if let n = args.firstIndex(of: "-qaStudy"), n + 1 < args.count {
                    runNativeStudy(args[n + 1], in: documents)
                    return
                }
                if let n = args.firstIndex(of: "-qaOST") {
                    guard n + 1 < args.count else { return failTour("Missing OST route", documents) }
                    profileSoundtrack(args[n + 1], at: documents)
                    return
                }
            #endif
            #if DEBUG || targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("-qaPrewarm") {
                    Task { @MainActor in
                        do {
                            try await self.auditWarmup(documents)
                        } catch { self.failTour(String(describing: error), documents) }
                    }
                    return
                }
                if ProcessInfo.processInfo.arguments.contains("-qaStress") {
                    runStressRoom(documents)
                    return
                }
            #endif
            if ProcessInfo.processInfo.arguments.contains("-qaPerformance") {
                guard let concert = stages.last, concert.venue == .concert else {
                    return failTour("No concert to profile", documents)
                }
                let entry = ClarityTiming.begin("Stage entry")
                presentPage(.stage(concert.id))
                afterProfileEntry { [weak self] in
                    entry.end()
                    self?.game.profileClock = []
                    self?.collectConcert(concert, documents)
                }
                return
            }
            #if DEBUG
                if frameAudit.enabled {
                    Task { @MainActor in
                        do {
                            try await self.runFrameAudit(documents)
                        } catch {
                            self.failTour(String(describing: error), documents)
                        }
                    }
                    return
                }
            #endif
            if ProcessInfo.processInfo.arguments.contains("-qaShowcase") {
                prepareShowcase(documents)
                return
            }
            showTourStop(documents)
        } catch {
            failTour(error.localizedDescription, documents)
        }
    }

    // Wait for the actual upload and the audio barrier. Keep this cost in
    // the entry span, then measure two warm-up seconds plus five full minutes.
    func afterProfileEntry(rendered: Bool = false, _ action: @escaping () -> Void) {
        game.sound.afterPreparation { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                while !self.game.prewarm.ready || !self.game.audioReady
                    || (rendered && (self.game.bus.tick == 0 || self.game.frameSamples.count < 2))
                {
                    try await Task.sleep(nanoseconds: 10_000_000)
                }
                action()
            }
        }
    }

    #if DEBUG || targetEnvironment(simulator)
        // Separate launch so the inventory walk cannot prime the five-minute capture.
        private func auditWarmup(_ documents: URL) async throws {
            var inspected = [Int]()
            for stage in stages {
                presentPage(.stage(stage.id))
                qaEntry()
                while game.entryHeld || !game.prewarm.ready || game.bus.tick < 2 {
                    try await Task.sleep(nanoseconds: 20_000_000)
                }
                guard game.bus.stage.id == stage.id, ClarityTiming.isPlaying else {
                    return failTour("No active stage in warm-up audit", documents)
                }
                for rider in stage.cast {
                    // The inventory walk clears the selection before the next frame.
                    game.selectFromList(rider, presentImmediately: true)
                    game.qaFrame(nil)
                }
                try await Task.sleep(nanoseconds: 100_000_000)
                inspected.append(stage.id)
            }
            try ClarityTiming.export(to: documents, file: "Prewarm.json", stages: inspected)
        }
    #endif

    private func collectConcert(_ concert: StageDefinition, _ documents: URL, landed: Bool = false) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, let samples = self.game.profileClock else { return }
            if let start = samples.first, let end = samples.last, end.frame - start.frame >= 302 {
                self.game.profileClock = nil
                do {
                    try ClarityTiming.export(to: documents)
                    try ClarityTiming.exportFrames(to: documents, stamps: samples.count)
                    try JSONEncoder().encode(samples).write(
                        to: documents.appendingPathComponent("Performance.json"), options: .atomic)
                } catch { self.failTour(error.localizedDescription, documents) }
                return
            }
            // Exercise one actual drop via the same accessibility input path as a player.
            // An idle concert cannot produce a measurement for the landing sound.
            var requested = landed
            if !requested, self.game.bus.tick >= 180 {
                let room = self.game.bus
                for who in room.stage.cast {
                    guard let source = room.seating.seat(of: who),
                        let target = room.graph.ids.first(where: { seat in
                            if seat != source, case .lands = room.drop(who, on: seat) { return true }
                            return false
                        })
                    else { continue }
                    self.game.selectFromList(who)
                    requested = self.game.chooseSpoken(target)
                    break
                }
            }
            if self.game.bus.ended {
                self.game.reset(seed: 227, stage: concert)
            }
            self.collectConcert(concert, documents, landed: requested)
        }
    }

    private func showTourStop(_ documents: URL) {
        let stops = TourStop.allCases
        guard tourIndex <= stops.count else {
            do {
                guard !tourProfile.isEmpty else { return failTour("No frame samples", documents) }
                try tourProfile.write(
                    to: documents.appendingPathComponent("TourProfile.txt"), atomically: true, encoding: .utf8
                )
                try "done\n".write(
                    to: documents.appendingPathComponent("TourReady.txt"), atomically: true, encoding: .utf8)
            } catch { failTour(error.localizedDescription, documents) }
            return
        }
        let stop = stops[tourIndex - 1]
        switch stop {
        case .opening: presentPage(.opening)
        case .menu: presentPage(.menu)
        case .map: presentPage(.map, focus: journey.current)
        case .settings: presentPage(.settings)
        case .transition:
            guard let cafe = stages.first(where: { $0.venue == .cafe }) else {
                return failTour("Missing cafe", documents)
            }
            presentPage(.transition(cafe.id))
        case .lanternNight: presentPage(.ending(.lanternNight))
        case .quietRideHome: presentPage(.ending(.quietRideHome))
        #if targetEnvironment(simulator)
            case .guideStill, .guideDrag, .guideLanded, .arriving,
                .viewLandmark, .wrongSide, .viewSunlight, .viewWater, .happy:
                playtestStop(stop, documents)
                return
            case .resetConfirm:
                tourArrival = false
                guard qaSavedMenu(confirm: true) else {
                    return failTour("Reset confirmation unavailable", documents)
                }
            case .freshMenu:
                qaFreshMenu()
            case .rush, .remix:
                guard let route = stop.mode?.verified(in: stages) else {
                    return failTour("No verified route for " + stop.rawValue, documents)
                }
                presentTourRoute(route)
                guard game.isolated, game.bus.stage.fingerprint == route.stage.fingerprint else {
                    return failTour("Wrong route at " + stop.rawValue, documents)
                }
                game.cabin.capture(zoom: 1)
                // Use the same in-memory mastery preview as the RG-2 mode audit.
                if case .remix = route { completionTicket.mastery = [.par, .ripple, .remix] }
            case .postcard:
                // Show the café keepsakes on the next crossing. The first crossing stays unchanged.
                guard let theater = stages.first(where: { $0.venue == .theater }),
                    let bytes = try? PropertyListEncoder().encode(["stamps": StoryBook().goals(in: .cafe)]),
                    let book = try? PropertyListDecoder().decode(StoryBook.self, from: bytes)
                else { return failTour("Missing café postcard", documents) }
                presentPage(.transition(theater.id), tourBook: book)
        #endif
        case .pause:
            presentPage(.stage(stages[0].id))
            openPause()
        case .result:
            resumeRide()
            presentPage(.stage(stages[0].id))
            previewResult()
        case .bus, .cafe, .theater, .wedding, .ferry, .concert,
            .busZ1, .busZ2, .cafeZ1, .cafeZ2, .theaterZ1, .theaterZ2, .weddingZ1, .weddingZ2, .ferryZ1,
            .ferryZ2, .concertZ1, .concertZ2:
            let venue = stop.venue
            let selection = stages.filter { $0.venue == venue }
            guard let stage = venue == .concert ? selection.last : selection.first else {
                return failTour("Missing venue " + stop.rawValue, documents)
            }
            presentPage(.stage(stage.id))
            let before = game.bus.hash
            game.cabin.capture(zoom: stop.zoom)
            guard before == game.bus.hash else { return failTour("Camera modified state", documents) }
        }
        // Let SpriteKit complete layout and present the first frames before the host reads the marker.
        DispatchQueue.main.asyncAfter(deadline: .now() + (stop == .concert ? 4.0 : 1.0)) { [weak self] in
            self?.markTourStop(stop, documents, attempts: 0)
        }
    }

    #if targetEnvironment(simulator)
        // Only the isolated screenshot tour drives inputs. All moves go through
        // the ordinary session and every scenery change runs its full timeline.
        private func playtestStop(_ stop: TourStop, _ documents: URL) {
            guard stages.count >= 4 else { return failTour("Missing bus stops", documents) }
            tourArrival = true
            switch stop {
            case .guideStill, .guideDrag: presentPage(.stage(stages[0].id))
            case .viewLandmark, .viewSunlight, .viewWater, .happy: presentPage(.stage(stages[3].id))
            default: break
            }
            afterProfileEntry(rendered: true) { [weak self] in
                guard let self, self.tour, self.game.isolated else { return }
                let game = self.game
                switch stop {
                case .guideStill:
                    game.preferences.reduced = true
                    game.qaFrame(nil)
                case .guideDrag:
                    let goal = SeatID(0)
                    game.qaFrame(
                        Lift(rider: .duckling, position: game.cabin.head(goal).adding(72, -88), target: goal))
                case .guideLanded:
                    guard let move = Move(.duckling, to: SeatID(0), in: game.bus.seating) else {
                        return self.failTour("No legal tutorial move", documents)
                    }
                    game.qaFrame(nil, solution: [move])
                case .arriving: break
                case .viewLandmark, .viewSunlight, .viewWater:
                    let tick = stop == .viewLandmark ? 0 : (stop == .viewSunlight ? 1800 : 3600)
                    game.tourAdvance(to: tick)
                    game.selectFromList(.cat, presentImmediately: true)
                case .wrongSide:
                    let wrong = SeatID(3)
                    game.qaFrame(
                        Lift(rider: .cat, position: game.cabin.head(wrong).adding(-58, 36), target: wrong))
                case .happy:
                    guard let solution = Solver.path(game.bus, depth: 4) else {
                        return self.failTour("No early Sparrow Crossing solution", documents)
                    }
                    game.qaFrame(nil, solution: solution)
                default: return self.failTour("Unexpected playtest scene", documents)
                }
                let delay = stop == .guideLanded ? 0.35 : (stop == .arriving ? 1.15 : 0.78)
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    self?.markTourStop(stop, documents, attempts: 0)
                }
            }
        }

        private func playtestVisible(_ stop: TourStop) -> Bool {
            switch stop {
            case .guideStill, .guideDrag:
                return game.bus.stage.isTutorial && game.cabin.firstGuide.isShowing
                    && (stop == .guideStill ? game.guide.step == .guide : game.guide.step == .dragging)
            case .guideLanded:
                return game.guide.step == .landed && game.bus.happy
            case .arriving:
                return !arrival.isHidden && arrival.isArriving && arrival.progress > 0
            case .viewLandmark, .viewSunlight, .viewWater, .wrongSide:
                let phase = stop == .viewSunlight ? 1 : (stop == .viewWater ? 2 : 0)
                let windows = phase == 1 ? [3, 7, 11] : [0, 4, 8]
                return game.bus.stage.fingerprint == stages[3].fingerprint && game.bus.phase == phase
                    && game.cabin.viewSeats == Set(windows.map { SeatID($0) })
                    && (stop != .wrongSide || game.cabin.wrongViewSeat == SeatID(3))
            case .happy:
                return game.bus.happy && !hurry.isHidden && !arrival.isHidden && !arrival.isArriving
            default: return true
            }
        }
    #endif

    private func markTourStop(_ stop: TourStop, _ documents: URL, attempts: Int) {
        guard let canvas = viewIfLoaded as? SKView, canvas.scene != nil, !canvas.bounds.isEmpty else {
            return failTour("Missing layout at " + stop.rawValue, documents)
        }
        if (stop == .pause || stop == .result) && !canvas.isPaused {
            return failTour("INV-59 playing behind modal " + stop.rawValue, documents)
        }
        #if targetEnvironment(simulator)
            guard playtestVisible(stop) else {
                return failTour("Missing playtest evidence at " + stop.rawValue, documents)
            }
            if stop == .postcard {
                guard let page = canvas.scene as? Postcard else {
                    return failTour("Wrong postcard scene", documents)
                }
                for item in Keepsake.allCases {
                    guard let pin = page.tourPin(item),
                        pin.isAccessibilityElement, pin.accessibilityLabel == item.postcard(in: .cafe),
                        !pin.isHidden, pin.alpha > 0
                    else { return failTour("Missing café keepsake " + item.rawValue, documents) }
                }
            }
        #endif
        if let venue = stop.venue {
            guard canvas.scene === game, game.bus.stage.venue == venue else {
                return failTour("Wrong scene at " + stop.rawValue, documents)
            }
            if game.bus.tick == 0 || ((stop == .concert || stop.mode != nil) && game.frameSamples.count < 2) {
                guard attempts < 120 else {
                    return failTour("No rendered frames at " + stop.rawValue, documents)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                    self?.markTourStop(stop, documents, attempts: attempts + 1)
                }
                return
            }
            let clean = game.hasNoOverlay() && game.cabin.ready && noHUD(in: canvas)
            guard ticketIsVisible else {
                return failTour("Pause ticket hidden at " + stop.rawValue, documents)
            }
            guard abs(game.cabin.zoom - stop.zoom) < 0.001, game.cabin.shellAlpha <= 0.2 else {
                return failTour("Camera drift at " + stop.rawValue, documents)
            }
            if stop.zoom == 1 && !game.cabin.verifyGeometry(bus: game.bus) {
                return failTour("Geometry failed at " + stop.rawValue, documents)
            }
            if let mode = stop.mode {
                canvas.layoutIfNeeded()
                guard note.superview === canvas, completionTicket.superview === canvas,
                    !completionTicket.isHidden, !note.isHidden
                else { return failTour("Missing mode controls at " + stop.rawValue, documents) }
                switch mode {
                case .rush:
                    guard let clock = game.rushClock, clock.remainingTicks > 0,
                        completionTicket.rushClock == clock
                    else { return failTour("Missing Rush gauge", documents) }
                case .remix:
                    guard game.bus.stage.remix == .wedding, completionTicket.rushClock == nil,
                        completionTicket.mastery == [.par, .ripple, .remix]
                    else { return failTour("Missing Remix stamps", documents) }
                }
            } else if stop.zoom == 1 {
                do {
                    try frameAudit.recordGallery(self, at: documents)
                } catch { return failTour(error.localizedDescription, documents) }
            }
            if stop == .bus {
                if game.bus.stage.isTutorial && game.preferences.hints && BuildOptions.lessons {
                    guard let first = game.guide.firstVisibleTick, first <= Ride.hz,
                        game.cabin.firstGuide.isShowing
                    else { return failTour("Missing first ride path", documents) }
                }
                guard RuleArt.badgesReadable() else {
                    return failTour("INV-55 badge rendering", documents)
                }
                RideLog.runQA(clean: clean)
            }
            guard clean else {
                return failTour("Label, meter or missing cabin at " + stop.rawValue, documents)
            }
            if stop == .concert {
                let samples = game.frameSamples.filter { $0.isFinite && $0 > 0 }.sorted()
                guard let peak = samples.last, samples.count >= 2 else {
                    return failTour("Invalid sample set", documents)
                }
                func milliseconds(_ value: Double) -> String { String(format: "%.2f", value * 1000) }
                func percentile(_ p: Int) -> String {
                    milliseconds(samples[(samples.count * p + 99) / 100 - 1])
                }
                let slow = samples.filter { $0 > 0.025 }.count
                tourProfile = """
                    Simulator concert stage \(game.bus.stage.id), \(game.bus.graph.count) seats and \(game.bus.stage.cast.count) riders
                    \(samples.count) frame intervals over \(milliseconds(samples.reduce(0,+))) ms
                    p50 \(percentile(50)) ms, p95 \(percentile(95)) ms, peak \(milliseconds(peak)) ms
                    \(slow) intervals above 25 ms
                    """ + "\n"
            }
        }
        do {
            try (stop.rawValue + "\n").write(
                to: documents.appendingPathComponent("TourReady.txt"), atomically: true, encoding: .utf8)
            waitForCapture(stop, documents)
        } catch { failTour(error.localizedDescription, documents) }
    }

    // INV-56 narrows the text exemption to the actual controller-owned
    // views. A fake overlay with a copied identifier still fails this walk.
    func noHUD(in host: UIView, textIn: UIView? = nil) -> Bool {
        if host.isHidden || host.alpha == 0 { return true }
        let margin = host === arrival || host === hurry
        if margin {
            let safe = view.bounds.inset(by: view.safeAreaInsets)
            let plan = PlayWindow(safe: safe, tablet: traitCollection.userInterfaceIdiom == .pad)
            guard plan.top.contains(host.frame) else { return false }
        }
        let region = (host === note || host === completionTicket || host === banner || margin) ? host : textIn
        if let label = host as? UILabel {
            guard let region else { return false }
            let text = label.attributedText?.string ?? label.text ?? ""
            if text.contains(where: { $0.isNumber }) {
                guard region === completionTicket, label.accessibilityIdentifier == "ride.count",
                    text.range(of: #"^[0-8]/[0-8]( → (~|[0-8]/[0-8]))?$"#, options: .regularExpression) != nil
                else { return false }
            }
        }
        if host is UITextView || host is UITextField || host is UIProgressView || host is UISlider {
            return false
        }
        return host.subviews.allSatisfy { noHUD(in: $0, textIn: region) }
    }

    private func waitForCapture(_ stop: TourStop, _ documents: URL) {
        // A previous marker can still be present. Only this exact ACK advances the scene.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self else { return }
            let ack = try? String(
                contentsOf: documents.appendingPathComponent("TourAck.txt"), encoding: .utf8)
            guard ack == stop.rawValue + "\n" else { return self.waitForCapture(stop, documents) }
            self.tourIndex += 1
            self.showTourStop(documents)
        }
    }

    private func failTour(_ message: String, _ documents: URL) {
        let text = "FAIL " + message + "\n"
        print(text)
        try? text.write(
            to: documents.appendingPathComponent("TourReady.txt"), atomically: true, encoding: .utf8)
    }
}

extension RideController {
    /// Give the recorder a stable frame before it starts. Acknowledgements
    /// keep cold launches and shader preparation outside the recorded clip.
    private func prepareShowcase(_ documents: URL) {
        guard tour, let tutorial = stages.first(where: { $0.isTutorial }) else { return }
        presentPage(.stage(tutorial.id))
        game.cabin.capture(zoom: 0.65)
        let flag = documents.appendingPathComponent("TourReady.txt")
        try? "wide\n".write(to: flag, atomically: true, encoding: .utf8)
        awaitRecorder(documents, start: tutorial.id)
    }

    private func awaitRecorder(_ documents: URL, start: Int) {
        let ack = documents.appendingPathComponent("TourAck.txt")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self else { return }
            guard (try? String(contentsOf: ack, encoding: .utf8)) == "roll\n" else {
                self.awaitRecorder(documents, start: start)
                return
            }
            self.presentPage(.stage(start))
            self.game.cabin.establish(reduced: false)
            self.showcase(documents)
        }
    }

    private func showcase(_ documents: URL) {
        func at(_ delay: Double, _ action: @escaping (RideController) -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, self.tour else { return }
                action(self)
            }
        }
        at(3.0) { $0.game.previewPeek(.duckling) }
        at(4.7) { $0.game.previewPeek(nil) }
        at(5.5) { $0.game.previewSwap() }
        at(9.2) { owner in
            guard owner.game.bus.happy, owner.game.bus.metrics.committed == 1 else {
                owner.failTour("Tutorial swap failed", documents)
                return
            }
            if let cafe = owner.stages.first(where: { $0.venue == .cafe }) {
                owner.presentPage(.transition(cafe.id))
            }
        }
        at(11.8) { owner in
            if let ferry = owner.stages.first(where: { $0.venue == .ferry }) {
                owner.presentPage(.stage(ferry.id))
            }
        }
        at(14.8) { owner in
            if let concert = owner.stages.last { owner.presentPage(.stage(concert.id)) }
        }
        at(17.2) { $0.presentPage(.ending(.lanternNight)) }
        at(20.0) { owner in
            let flag = documents.appendingPathComponent("TourReady.txt")
            guard (try? String(contentsOf: flag, encoding: .utf8)) == "wide\n" else { return }
            try? "done\n".write(to: flag, atomically: true, encoding: .utf8)
        }
    }
}
