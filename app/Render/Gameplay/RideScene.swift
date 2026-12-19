import UIKit
import SpriteKit
import os.signpost
import Darwin

final class RideScene: SKScene {
    let cabin = Cabin()
    let sound = BusAudio()
    var preferences = Preferences()
    var onFinish: ((Int, Int) -> Void)?
    var measuring = false
    private(set) var frameSamples = [Double]()
    // The SpriteKit clock stays continuous across concert resets.
    var profileClock: [FrameStamp]?
    let prewarm = Prewarm()
    private var audioGeneration = 0
    private(set) var audioReady = false

    private func markPlay(_ playing: Bool) {
        Art.playing = playing
        ClarityTiming.isPlaying = playing
    }

    override func willMove(from view: SKView) {
        prewarm.detachScene()
        phases = ClarityTiming.ScenePhases()
        haptics.reset()
        markPlay(false)
        super.willMove(from: view)
    }
    var isolated = false
    private var finished: Bool {
        if let playback { return bus.tick >= playback.ticks }
        return onFinish != nil ? session.finished : bus.ended
    }
    var awaitingAdvance: Bool { finished && onFinish != nil && playback == nil }
    var onFastAvailable: ((Bool) -> Void)?
    var onEntrySkipped: (() -> Void)?
    var entryHeld = false
    var onReading: ((RuleReadout, Bool) -> Void)?
    private var signTrace: [RideLog.SignSample] = []
    private var fast = false
    private var lastFastAvailable = false
    private var pressed: CGFloat = 0
    private var manualHint: RideHint.Level?
    var canUndo: Bool { session.canUndo && !finished && playback == nil }
    var isManipulating: Bool {
        hand != nil || finger != nil || !pending.isEmpty || !bus.swaps.isEmpty || !bus.buffered.isEmpty
    }
    var onWorse: ((Species) -> Void)?
    var onChain: ((Int) -> Void)?
    var rushClock: RushClock? { session.rushClock }
    func beginRush(_ wave: RushWave) { session.beginRush(wave) }
    var undos: Int { session.undos }
    var masteryStamps: Set<MasteryStamp> {
        guard awaitingAdvance, rushClock == nil else { return [] }
        return MasteryStamp.earned(in: bus, finished: true, undos: undos, earnedRipple: session.earnedRipple)
    }
    var settledTicks: Int { session.settledTicks }
    var firstHappyTick: Int? { session.firstHappyTick }
    private var lesson = GlyphLesson()
    private(set) var guide = GuidedRide()
    private var introduce = true
    private var noteConcern: Species?
    private(set) var demoCount = 0
    private var previewDrag = false

    // Only the isolated simulator tour drives this gesture. Production moves
    // still pass through the input queue, animations and scoring.
    func previewSwap() {
        guard isolated, bus.stage.isTutorial, let start = bus.seating.seat(of: .duckling),
            let end = bus.seating.seat(of: .owl)
        else { return }
        previewDrag = true
        let a = cabin.feet(start)
        let b = cabin.feet(end)
        let move = SKAction.customAction(withDuration: 1.2) { [weak self] _, elapsed in
            let t = min(1, elapsed / 1.2)
            let pos = a.mixed(b, t).adding(0, 106 * sin(t * .pi))
            self?.hand = Lift(rider: .duckling, position: pos, target: t > 0.45 ? end : nil)
        }
        let release = SKAction.run { [weak self] in
            guard let self, self.previewDrag else { return }
            self.cabin.dropped(.duckling, vector: .zero)
            self.pending.append(.drop(.duckling, end))
            self.hand = nil
            self.previewDrag = false
        }
        run(.sequence([move, release]), withKey: "tourSwap")
    }

    func previewPeek(_ rider: Species?) {
        guard isolated else { return }
        tracking = rider
        pressed = runningTime
    }

    private var canSkipTime: Bool {
        !finished && playback == nil && !entryHeld && !cabin.isEstablishing && session.canFastForward
    }
    func speed(_ held: Bool) { fast = held && canSkipTime }
    func requestHint() {
        manualHint = RideHint.next(after: manualHint, visible: cabin.hint?.level)
        lastInteraction = bus.tick
        if let hint = session.hint(idle: 0, enabled: preferences.hints, requested: true) {
            chosen = hint.rider
        }
        redraw()
    }
    func snapshot() {
        guard !isolated, playback == nil, !finished else { return }
        os_signpost(.begin, log: Art.trace, name: "Checkpoint")
        defer { os_signpost(.end, log: Art.trace, name: "Checkpoint") }
        session.saveSnapshot(commands, pending: pending)
    }
    func restorePausedRide() -> Bool {
        guard !isolated, playback == nil, let saved = session.resumeSnapshot() else { return false }
        commands = saved.commands
        pending = saved.pending
        lastInteraction = bus.tick
        sound.setHappy(bus.happy)
        prewarm.prepare(bus)
        if cabin.ready {
            cabin.configure(bus)
            redraw()
        }
        return true
    }
    func clearCheckpoint() { if !isolated { session.clearSnapshot() } }
    func pinch(_ gesture: UIPinchGestureRecognizer) {
        guard !finished, !entryHeld, !cabin.isEstablishing else { return }
        if gesture.state == .began { cancelTouch(keepSelection: true) }
        cabin.pinch(scale: gesture.scale, at: gesture.location(in: view), began: gesture.state == .began)
    }
    private let spoken = SeatAccess()
    private var nextSpokenTick = 0
    private let session = RideSession()
    var bus: State { session.state }
    private var accumulated: TimeInterval = 0
    private var previousFrame: TimeInterval?
    private var runningTime: CGFloat = 0
    private var commands = [Command]()
    private var pending = [InputEvent]()
    private var playback: Replay?
    private var playbackIndex = 0
    private var lastInteraction = 0
    private var hand: Lift?
    private var chosen: Species?
    private var finger: UITouch?
    private var origin = CGPoint.zero
    private var previous = CGPoint.zero
    private var push = CGVector.zero
    private var tracking: Species?
    private var retouch: Species?
    private var multi = false
    private var recovery: [Int?] = [nil]
    private var disrupted = 0
    private var peakFrame = 0
    private var slowFrames = 0
    private var voiceIndex = 0
    private var nextVoice = 88
    private var endTime: CGFloat?
    private let haptics = HapticChoreographer(output: RideHapticOutput())
    private let automated = ProcessInfo.processInfo.arguments.contains {
        $0 == "-qaTour" || $0 == "-qaReplay"
    }
    // Daily Seat, Rush and Remix isolate save data but are interactive.
    private var silentPlayback: Bool {
        automated || measuring || playback != nil || profileClock != nil || view?.window == nil
    }

    func stampTicket() {
        haptics.stamped()
    }

    private var reduced: Bool { preferences.reduced || UIAccessibility.isReduceMotionEnabled }

    override func didMove(to view: SKView) {
        prewarm.attachScene()
        backgroundColor = Art.shadow
        if !cabin.ready {
            prewarm.prepare(bus)
            cabin.install(in: self)
            cabin.configure(bus)
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-demo") { watchDemo() } else if args.contains("-replayLast") { watchLast() }
            redraw()
        }
    }
    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        if cabin.ready { cabin.layout(size) }
    }
    func running(_ enabled: Bool) {
        previousFrame = nil
        if !enabled { fast = false; cancelTouch(keepSelection: true) }
    }
    func saveProgress() {
        guard !isolated, playback == nil, bus.tick > 0 else { return }
        os_signpost(.begin, log: Art.trace, name: "Save ride")
        defer { os_signpost(.end, log: Art.trace, name: "Save ride") }
        let replay = session.trace(commands)
        let summary = RideLog.Summary(
            signTrace: signTrace, seed: bus.seed, tick: bus.tick, finished: finished, counters: bus.metrics,
            recoveryTicks: recovery, finalHash: String(bus.hash, radix: 16),
            peakFrameMilliseconds: peakFrame, slowFrames: slowFrames,
            invariantViolations: session.invariantViolations)
        RideLog.save(replay, summary: summary)
    }
    func reset(
        seed: UInt64, tuning: Tuning = Tuning(), guarded: Bool = false, stage: StageDefinition? = nil,
        systemic: Bool? = nil
    ) {
        markPlay(false)
        let resetSpan = ClarityTiming.begin("Scene reset")
        defer { resetSpan.end() }
        // An active scene may have drawn the last tick in this very frame.
        // Reset gameplay immediately. The next update has zero delta and
        // presents tick zero once, even while the audio barrier is closed.
        let liveRestart =
            bus.ended && (stage ?? bus.stage).fingerprint == bus.stage.fingerprint
            && cabin.ready && prewarm.ready && !entryHeld && !cabin.isEstablishing
            && view?.scene === self && view?.isPaused == false && !isPaused
        saveProgress()
        removeAction(forKey: "tourSwap")
        previewDrag = false
        haptics.reset()
        introduce = true
        guide = GuidedRide()
        demoCount = 0
        noteConcern = nil
        cabin.clearDemonstration()
        nextSpokenTick = 0
        signTrace.removeAll(keepingCapacity: true)
        frameSamples.removeAll(keepingCapacity: true)
        playback = nil
        playbackIndex = 0
        session.start(
            stage ?? bus.stage, seed: seed, tuning: tuning, guarded: guarded,
            systemic: systemic ?? bus.exteriorSystemic)
        audioGeneration += 1
        let generation = audioGeneration
        audioReady = false
        sound.enter(bus.stage.venue)
        sound.afterPreparation { [weak self] in
            guard let self, generation == self.audioGeneration else { return }
            self.audioReady = true
        }
        prewarm.prepare(bus)
        commands.removeAll()
        pending.removeAll()
        recovery = [nil]; disrupted = 0; slowFrames = 0; peakFrame = 0
        voiceIndex = 0; nextVoice = 88
        endTime = nil; lastInteraction = 0
        fast = false; lastFastAvailable = false; manualHint = nil
        previousFrame = nil; accumulated = 0
        sound.setHappy(false)
        cancelTouch()
        cabin.reset()
        if cabin.ready {
            cabin.configure(bus)
            if !liveRestart { redraw() }
        }
    }
    func watchLast() {
        guard let ride = try? RideLog.latest() else { return }
        guard let route = try? RideLog.route(for: ride) else { return }
        reset(
            seed: ride.seed, tuning: ride.tuning, guarded: ride.commitGuard, stage: route,
            systemic: ride.exteriorSystemic)
        playback = ride
    }
    func watchDemo() {
        guard let film = try? RideLog.golden() else { return }
        reset(seed: film.seed, tuning: film.tuning, guarded: film.commitGuard, stage: .legacy)
        playback = film
    }
    private var phases = ClarityTiming.ScenePhases()

    override func didEvaluateActions() {
        super.didEvaluateActions()
        phases.afterActions()
    }

    override func didFinishUpdate() {
        super.didFinishUpdate()
        phases.finish()
        prewarm.finishSceneUpdate()
    }

    override func update(_ currentTime: TimeInterval) {
        let stamp = FrameStamp(currentTime, tick: bus.tick)
        if profileClock != nil { ClarityTiming.beginFrame(stamp) }
        profileClock?.append(stamp)
        let phase = ClarityTiming.begin("Frame update", phase: true)
        defer {
            phase.end()
            if view?.scene === self { phases.afterUpdate() }
        }
        prewarm.enterFrame()
        guard prewarm.ready else { return }
        markPlay(!entryHeld && !cabin.isEstablishing && !finished && audioReady)
        let dt = max(0, currentTime - (previousFrame ?? currentTime))
        previousFrame = currentTime
        guard cabin.ready else { return }
        let span = min(0.2, dt)
        runningTime += CGFloat(span)
        if measuring && dt > 0 && frameSamples.count < 600 { frameSamples.append(dt) }
        if let endTime, runningTime - endTime >= 0.32, playback == nil, let finish = onFinish {
            self.endTime = nil
            finish(bus.stage.id, bus.metrics.happyTicks)
            return
        }
        if entryHeld || cabin.isEstablishing || !audioReady {
            redraw()
            return
        }
        sound.beginFrame()
        defer { sound.finishFrame() }
        if !finished {
            peakFrame = max(peakFrame, Int(min(dt, 60) * 1000))
            if dt > 0.025 { slowFrames += 1 }
            let rate = preferences.relax && playback == nil ? 0.7 : 1.0
            accumulated += span * rate * (fast ? 3 : 1)
            let quantum = 1.0 / Double(Ride.hz)
            while accumulated >= quantum && !finished {
                advance()
                accumulated -= quantum
                if fast && (bus.disruption || !canSkipTime) {
                    fast = false
                    accumulated = 0
                    break
                }
            }
        }
        redraw()
    }
    private func redraw() {
        if canSkipTime != lastFastAvailable {
            lastFastAvailable = canSkipTime
            onFastAvailable?(lastFastAvailable)
        }
        cabin.peekRider = !multi && hand == nil && runningTime - pressed >= 0.30 ? tracking?.rawValue : nil
        if cabin.peekRider != nil, let tracking { chosen = tracking }
        let focus = hand?.rider ?? chosen
        let reading = RuleReadout(
            bus, selected: focus, target: hand?.target, inFlight: hand != nil,
            pendingInput: !pending.isEmpty
                || (retouch != nil && bus.swaps.allSatisfy { $0.move.mover != retouch }))
        onReading?(reading, reduced)
        haptics.finishFrame(enabled: preferences.haptics, replay: silentPlayback)
        if let affected = noteConcern {
            noteConcern = nil
            onWorse?(affected)
        }
        let sample = signTrace.last
        if sample?.satisfiedMask != reading.satisfiedMask || sample?.selected != focus?.rawValue
            || sample?.happy != reading.happy || sample?.preview != reading.previewHappy
        {
            if signTrace.count >= 1024 { signTrace.removeFirst(256) }
            signTrace.append(
                .init(
                    tick: bus.tick, selected: focus?.rawValue, satisfiedMask: reading.satisfiedMask,
                    happy: reading.happy, preview: reading.previewHappy))
        }
        cabin.signs.mode = preferences.signs
        cabin.signs.reading = reading
        if bus.stage.isTutorial { updateGuide() }
        cabin.hint = nil
        if playback == nil && finger == nil && !cabin.isEstablishing && !finished,
            guide.step == .off || manualHint != nil,
            let hint = session.hint(
                idle: bus.tick - lastInteraction, enabled: preferences.hints, requested: manualHint != nil)?
                .showing(manualHint, idle: bus.tick - lastInteraction, tutorial: bus.stage.isTutorial),
            let from = bus.seating.seat(of: hint.rider)
        {
            let step = hint.level == .cause ? 1 : (hint.level == .trail ? 2 : 3)
            cabin.hint = (step, from.raw, hint.target?.raw ?? -1)
        }
        cabin.draw(
            bus, lift: hand, focus: focus, time: runningTime, idle: bus.tick - lastInteraction,
            reduced: reduced)
        if BuildOptions.lessons, preferences.hints, playback == nil, bus.tick > 0, !entryHeld,
            !cabin.isEstablishing, !finished
        {
            introduceGlyphs()
        }
        if bus.tick >= nextSpokenTick || bus.ended && nextSpokenTick <= bus.stage.duration {
            spoken.refresh(self, selected: chosen)
            nextSpokenTick = bus.tick + 12
        }

    }
    private func updateGuide() {
        let old = guide.step
        guide.observe(
            bus, enabled: preferences.hints && playback == nil && BuildOptions.lessons,
            entering: entryHeld || cabin.isEstablishing || (bus.tick == 0 && session.undos == 0),
            lifted: hand?.rider, over: hand?.target,
            waiting: !pending.isEmpty || (hand != nil && hand?.rider != .duckling),
            relaxed: preferences.relax)
        cabin.firstGuide.show(guide, in: cabin, time: runningTime, reduced: reduced)
        guard old != guide.step else { return }
        if guide.step == .guide && cabin.firstGuide.isShowing { demoCount += 1 }
        nextSpokenTick = 0
        if UIAccessibility.isVoiceOverRunning, let prompt = guide.announcement {
            let line = guide.step == .landed ? prompt + " Arriving…" : prompt
            UIAccessibility.post(notification: .announcement, argument: line)
        }
    }

    private func introduceGlyphs() {
        if introduce {
            lesson.begin(bus)
            introduce = false
            for item in lesson.pending {
                cabin.signs.accent(item.rider, worse: false, delay: 0, duration: 0.60, reduced: reduced)
            }
        }
        guard !bus.stage.isTutorial, !lesson.pending.isEmpty, finger == nil, hand == nil,
            bus.swaps.isEmpty
        else { return }
        let idle = bus.tick - lastInteraction
        let elapsed = preferences.relax ? idle * 10 / 7 : idle
        for item in lesson.demonstrations(idle: elapsed) {
            guard let from = bus.seating.seat(of: item.rider) else { continue }
            let to = item.example(in: bus) ?? from
            if item.wish == .company, chosen == nil {
                cabin.ring.teach(from, time: runningTime, reduced: reduced)
            }
            cabin.teachDrag(item.rider, from: from, to: to, still: reduced || to == from)
            demoCount += 1
        }
    }

    func vignette(_ speakers: [Species]) {
        guard !speakers.isEmpty else { return }
        cabin.wave(speakers, delay: 1.2)
        for rider in speakers {
            cabin.signs.accent(rider, worse: false, delay: 1.2, duration: 2, reduced: reduced)
        }
    }

    #if DEBUG || targetEnvironment(simulator)
        private var measuringLandings = false
        private var schedMicros: [Double] = []
        private var stampMillis: [Double] = []
        private var observedLosses = 0
        private var observedCascades = 0

        /// Drive normal queued exchanges in an isolated, solved room. The
        /// reverse of the most disruptive exchange exercises the same cascade
        /// in every variant. Never edit progress or the album from this probe.
        func qaFeedbackVariant() -> String {
            guard isolated, cabin.ready, bus.stage.id > 4 else { return "FAIL no active room" }
            if !bus.happy {
                guard let path = FeedbackFixture.path(bus) else { return "FAIL no solution" }
                qaFrame(nil, solution: path)
            }
            guard bus.happy else { return "FAIL setup" }
            var worst: (Species, SeatID, SeatID)?
            var affected = 0
            for who in bus.stage.cast {
                guard let from = bus.seating.seat(of: who) else { continue }
                for target in bus.graph.ids where target != from {
                    let result = bus.drop(who, on: target)
                    guard case .lands(let future, .worse) = result else { continue }
                    let count = future.stage.cast.filter { actor in
                        future.rules(actor).contains {
                            $0.need && !future.satisfied($0.preference, for: actor)
                        }
                    }.count
                    if count > affected {
                        worst = (who, from, target)
                        affected = count
                    }
                }
            }
            guard let (actor, origin, dest) = worst, affected >= 2 else { return "FAIL no chain pair" }
            let count = bus.metrics.committed
            schedMicros.removeAll(keepingCapacity: true)
            stampMillis.removeAll(keepingCapacity: true)
            observedLosses = 0
            observedCascades = 0
            measuringLandings = true
            defer { measuringLandings = false }
            for to in [dest, origin] {
                for _ in 0...bus.tuning.seatGraceTicks { advance() }
                guard let from = bus.seating.seat(of: actor), cabin.hit(cabin.head(to)) == to else {
                    return "FAIL release geometry"
                }
                routeRelease(actor, from: from, target: to, vector: .zero)
                for _ in 0...bus.tuning.animTicks { advance() }
                guard bus.seating.seat(of: actor) == to else { return "FAIL release" }
                redraw()
            }
            guard bus.happy, bus.metrics.committed - count == 2,
                schedMicros.count == 2, observedLosses == 1, observedCascades == (BuildOptions.chains ? 1 : 0)
            else { return "FAIL effect dispatch" }
            guard stampMillis.count == 2 else { return "FAIL stamp dispatch" }
            let delays = stampMillis.map { String(format: "%.2f", $0) }.joined(separator: ",")
            guard stampMillis.allSatisfy({ $0 <= 100 }) else { return "FAIL stampDispatchMS=\(delays)" }
            let priorOutside = bus.metrics.outside
            routeRelease(actor, from: origin, target: origin, vector: .zero)
            guard pending.isEmpty else { return "FAIL own seat" }
            routeRelease(actor, from: origin, target: nil, vector: .zero)
            guard pending.count == 1 else { return "FAIL outside release" }
            advance()
            guard bus.metrics.outside == priorOutside + 1, bus.metrics.committed == count + 2 else {
                return "FAIL outside disposition"
            }
            let times = schedMicros.map { String(format: "%.2f", $0) }.joined(separator: ",")
            return
                "PASS S-F=B S-K=B commits=2 own=1 outside=1 worse=\(observedLosses) chains=\(observedCascades) size=\(affected) dispatchCPUus=\(times) stampDispatchMS=\(delays)"
        }
    #endif

    private func react(_ effect: LandingFeel) {
        #if DEBUG || targetEnvironment(simulator)
            let start = measuringLandings ? clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) : 0
            defer {
                if measuringLandings {
                    let elapsed = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start
                    schedMicros.append(Double(elapsed) / 1000)
                    if effect.concern != nil { observedLosses += 1 }
                    if !effect.chain.isEmpty { observedCascades += 1 }
                }
            }
        #endif
        cabin.commit(effect.move, tick: bus.tick, reduced: reduced)
        haptics.landed(sweep: effect.sweep, frown: effect.concern != nil)
        if let rider = effect.concern {
            sound.cue("hmm")
            if bus.seating.seat(of: rider) != nil {
                chosen = rider
                noteConcern = rider
            }
            cabin.grumble(rider)
            cabin.signs.accent(rider, worse: true, delay: 0, duration: 0.12, reduced: reduced)
        }
        if !effect.chain.isEmpty {
            for (n, rider) in effect.chain.enumerated() {
                cabin.signs.accent(
                    rider, worse: false, delay: Double(n) * 0.09, duration: 0.09, reduced: reduced)
            }
            sound.chain(effect.chain.count)
            if let bonus = effect.ripple, playback == nil { session.grant(bonus) }
            if effect.sweep && !reduced { cabin.sweep(effect.chain, bus) }
            if !isolated && playback == nil { onChain?(effect.chain.count) }
        }
    }

    private func advance() {
        if let playback {
            while playbackIndex < playback.inputs.count && playback.inputs[playbackIndex].tick == bus.tick + 1
            {
                pending.append(playback.inputs[playbackIndex].event)
                playbackIndex += 1
            }
        }
        if !pending.isEmpty {
            commands += pending.map { Command(tick: bus.tick + 1, event: $0) }
            lastInteraction = bus.tick
        }
        let oldHappy = bus.happy
        // Drops can settle immediately on departure or on the final tick.
        let idle = pending.isEmpty && bus.swaps.isEmpty && bus.tick + 1 < bus.stage.duration
        let prior = idle ? nil : bus
        let expired = bus.metrics.expired
        let cancelled = bus.metrics.cancelled
        let beforeUndo = bus.metrics.undos
        let dispatchSpan = ClarityTiming.begin("Session dispatch")
        session.dispatch(pending)
        let landedAt = bus.lastCommits.isEmpty ? 0 : CACurrentMediaTime()
        dispatchSpan.end()
        #if DEBUG || targetEnvironment(simulator)
            let probe = measuringLandings && !bus.lastCommits.isEmpty
            let committedAt = landedAt
        #endif
        if !bus.lastCommits.isEmpty { sound.land(since: landedAt, winning: !oldHappy && bus.happy) }
        pending.removeAll(keepingCapacity: true)
        sound.observe(bus)
        if bus.metrics.expired > expired || (bus.disruption && bus.metrics.cancelled > cancelled) {
            sound.cue("breeze")
        }
        if (2...4).contains(bus.stage.id), bus.phase > 0, bus.exterior.at == bus.tick {
            cabin.signs.graceUntil = bus.tick + 3 * Ride.hz / 2
        }
        if bus.disruption || !bus.lastCommits.isEmpty { manualHint = nil }
        if bus.disruption {
            disrupted = bus.tick
            recovery.append(nil)
            nextVoice = bus.tick + 30
            if bus.event?.isTransit == true { sound.cue("door") }
            if let rider = tracking, bus.seating.seat(of: rider) == nil { cancelTouch() }
            if let rider = chosen, bus.seating.seat(of: rider) == nil { chosen = nil }
        }
        if bus.happy && recovery[recovery.count - 1] == nil {
            recovery[recovery.count - 1] = bus.tick - disrupted
        }
        if !bus.lastCommits.isEmpty {
            let landingSpan = ClarityTiming.begin("Landing effects")
            if let prior {
                let eventSpan = ClarityTiming.begin("Landing decisions")
                let events = LandingFeel.events(from: prior, to: bus, chains: BuildOptions.chains)
                eventSpan.end()
                for event in events { react(event) }
                if events.allSatisfy({ $0.chain.isEmpty }) && BuildOptions.juice {
                    sound.signsSatisfied(1)
                }
            }
            #if DEBUG || targetEnvironment(simulator)
                // Measure render and audio request dispatch. Player execution
                // and hardware output are separate from main-thread latency.
                if probe {
                    stampMillis.append((CACurrentMediaTime() - committedAt) * 1000)
                }
            #endif
            landingSpan.end()
            nextVoice = bus.tick + 53
        } else if beforeUndo != bus.metrics.undos {
            sound.cue("breeze")
        }
        // A sweep landing on the last tick still buys the full grace period.
        session.consumeRushTick()
        if oldHappy != bus.happy {
            sound.setHappy(bus.happy)
            if bus.happy && BuildOptions.completion {
                sound.resolve()
                cabin.resolve()
                if !reduced {
                    cabin.burst(at: Art.planCenter.adding(-280, 35), celebrate: true)
                    cabin.burst(at: Art.planCenter.adding(280, 35), celebrate: true)
                }
            }
        }
        if bus.tick >= nextVoice && !bus.happy && bus.swaps.isEmpty && hand == nil {
            let concerned = Species.allCases.filter {
                bus.seating.seat(of: $0) != nil && bus.concern($0) != nil
            }
            if !concerned.isEmpty {
                let needs = concerned.filter { bus.satisfaction($0) < Ride.upset }
                let pool = needs.isEmpty ? concerned : needs
                let voice = pool[voiceIndex % pool.count]
                sound.cue(Art.names[voice.rawValue])
                voiceIndex += 1
            }
            nextVoice = bus.tick + 361
        }
        if finished {
            nextSpokenTick = 0
            endTime = runningTime
            sound.cue("door")
            cancelTouch()
            if !reduced && (rushClock == nil || bus.happy) {
                cabin.burst(at: Art.planCenter, celebrate: true)
            }
            saveProgress()
        } else if bus.tick.isMultiple(of: 1800) {
            saveProgress()
        }
    }

    // Tap to inspect or deselect. Drag to exchange, or use the two spoken choices.
    // A quick follow-up at the original seat retracts it before the handoff.
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if finished {
            if awaitingAdvance { return }
            if let endTime, runningTime - endTime > 0.9 {
                let seed = bus.seed &+ 1
                reset(seed: seed, tuning: bus.tuning, guarded: bus.commitGuard)
                sound.cue("door")
            }
            return
        }
        if entryHeld || cabin.isEstablishing {
            onEntrySkipped?()
            guard !entryHeld else { return }
        }
        if playback != nil { reset(seed: 227); return }
        manualHint = nil
        sound.skipCadence()
        cabin.skipCelebration()
        cabin.clearDemonstration()
        lastInteraction = bus.tick
        pressed = runningTime
        if finger != nil || touches.count > 1 {
            multi = true
            hand = nil; tracking = nil
            return
        }
        guard let touch = touches.first else { return }
        guard let view, cabin.playFrame.contains(touch.location(in: view)) else {
            chosen = nil
            return
        }
        finger = touch
        multi = false
        origin = touch.location(in: cabin.root)
        previous = origin; push = .zero
        retouch = bus.retouch(at: cabin.hit(origin))
        tracking = cabin.nearestRider(origin, in: bus)
        if let retouch { tracking = retouch }
        if tracking != nil {
            haptics.prepare(.lift, enabled: preferences.haptics, replay: silentPlayback)
        }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = finger, touches.contains(touch), !multi, let rider = tracking,
            let seat = bus.seating.seat(of: rider)
        else { return }
        let current = touch.location(in: cabin.root)
        if hand == nil {
            guard current.distance(to: origin) * cabin.root.xScale * cabin.zoom >= CGFloat(Ride.liftPoints)
            else { return }
            haptics.send(.lift, enabled: preferences.haptics, replay: silentPlayback)
            sound.cue("lift")
            haptics.prepare(.land, enabled: preferences.haptics, replay: silentPlayback)
            chosen = nil
        }
        let dx = (current.x - previous.x) * 1.45
        let dy = (current.y - previous.y) * 1.45
        push = CGVector(dx: max(-88, min(88, dx)), dy: max(-80, min(80, dy)))
        let within = view.map { cabin.playFrame.contains(touch.location(in: $0)) } ?? false
        let hit = within ? cabin.hit(current) : nil
        let target = hit == seat ? nil : hit
        if hand == nil || target != hand?.target {
            if let hand, HapticEvent.validHover(from: hand.target, to: target, rider: rider, in: bus) {
                haptics.send(.hoverValid, enabled: preferences.haptics, replay: silentPlayback)
            }
            cabin.ring.follow(
                bus, in: cabin, focus: rider, hover: target, time: runningTime, reduced: reduced)
        }
        let neutral = reduced ? 0 : (cabin.passenger(rider).height * 0.19)
        let y = cabin.feet(seat).y - origin.y + neutral
        hand = Lift(rider: rider, position: current.adding(0, max(-145, min(12, y))), target: target)
        previous = current
    }
    /// The same route handles a real touch and the isolated simulator audit.
    private func routeRelease(_ rider: Species, from origin: SeatID, target: SeatID?, vector: CGVector) {
        chosen = rider
        switch SeatRelease(origin: origin, target: target) {
        case .outside:
            pending.append(.outside)
            sound.cue("breeze")
        case .cancel:
            sound.cue("breeze")
        case .land(let destination):
            cabin.dropped(rider, vector: vector)
            pending.append(.drop(rider, destination))
            haptics.prepare(.stamp, enabled: preferences.haptics, replay: silentPlayback)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = finger, touches.contains(touch) else { return }
        defer { finger = nil; hand = nil; tracking = nil; retouch = nil; multi = false }
        guard !multi, !finished else { return }
        lastInteraction = bus.tick
        if hand == nil && cabin.peekRider != nil { cabin.peekRider = nil; return }
        let point = touch.location(in: cabin.root)
        let within = view.map { cabin.playFrame.contains(touch.location(in: $0)) } ?? false
        let target = within ? cabin.hit(point) : nil
        if let who = retouch, let swap = bus.swaps.last(where: { $0.move.mover == who }) {
            if target == swap.move.from || target == nil {
                pending.append(.cancel(who))
                sound.cue("breeze")
            } else if target == swap.move.to {
                pending.append(.confirm(who))
            } else if let target {
                let quick = bus.tick + 1 - swap.released <= bus.tuning.confirmTicks
                // The retarget fast path only accepts an uncontested
                // destination. Otherwise use the normal drop buffer.
                let busy = bus.swaps.contains { $0.move.from == target || $0.move.to == target }
                let redirect = quick && !busy && pending.isEmpty
                pending.append(redirect ? .retarget(who, target) : .drop(who, target))
            }
            chosen = nil
            return
        }
        if let hand, let origin = bus.seating.seat(of: hand.rider) {
            routeRelease(hand.rider, from: origin, target: target, vector: push)
        } else {
            // Inspection never silently exchanges the previous selection.
            inspectRider(tracking)
            if let chosen {
                sound.cue(bus.concern(chosen) == nil ? "lift" : Art.names[chosen.rawValue])
            }
        }
        nextSpokenTick = 0
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { cancelTouch() }
    func chooseSpoken(_ seat: SeatID) -> Bool {
        if awaitingAdvance || entryHeld || cabin.isEstablishing { return false }
        if finished { reset(seed: bus.seed &+ 1, tuning: bus.tuning, guarded: bus.commitGuard); return true }
        if playback != nil { reset(seed: 227); return true }
        if let source = chosen {
            if bus.seating.seat(of: source) != seat {
                pending.append(.drop(source, seat))
            }
            chosen = nil
        } else {
            guard let who = bus.seating.occupant(seat) else { return false }
            chosen = who
        }
        lastInteraction = bus.tick
        nextSpokenTick = 0
        return true
    }
    func refreshAccess() { if cabin.ready { spoken.refresh(self, selected: nil) } }
    func undo() {
        if playback == nil && !finished && !entryHeld && !cabin.isEstablishing {
            cancelTouch(keepSelection: true)
            pending.removeAll()
            if session.undo(&commands) {
                guide = GuidedRide()
                signTrace.removeAll { $0.tick > bus.tick }
                endTime = nil
                lastInteraction = bus.tick
                nextSpokenTick = 0
                accumulated = 0
                nextVoice = bus.tick + 60
                fast = false
                manualHint = nil
                if let chosen, bus.seating.seat(of: chosen) == nil { self.chosen = nil }
                cabin.reset()
                sound.skipCadence()
                sound.setHappy(bus.happy)
                sound.cue("breeze")
                redraw()
            } else if !bus.swaps.isEmpty || !bus.buffered.isEmpty {
                pending.append(.undo)
            }
        }
    }
    private func cancelTouch(keepSelection: Bool = false) {
        cabin.peekRider = nil
        finger = nil; hand = nil; tracking = nil; retouch = nil; multi = false
        if !keepSelection { chosen = nil }
    }

    func selectFromList(_ rider: Species, presentImmediately: Bool = false) {
        guard !isManipulating, !finished, !entryHeld, !cabin.isEstablishing,
            playback == nil, bus.stage.cast.contains(rider)
        else { return }
        manualHint = nil
        lastInteraction = bus.tick
        cabin.clearDemonstration()
        if bus.seating.seat(of: rider) != nil {
            if cabin.zoom > 1 { cabin.pan(to: rider, in: bus, reduced: reduced) }
            if !reduced { cabin.wave([rider]) }
            cabin.signs.accent(rider, worse: false, delay: 0, duration: 0.45, reduced: reduced)
        }
        // A seat can be chosen in the same turn. Commit the selection now
        // and let update publish the final note and ring once per frame.
        if chosen != rider {
            chosen = rider
            nextSpokenTick = 0
        }
        // Paused views have no update callback. VoiceOver needs the
        // selected rider and move actions before the next activation.
        if presentImmediately || isPaused || view?.isPaused != false || UIAccessibility.isVoiceOverRunning {
            redraw()
        }
    }

    private func inspectRider(_ rider: Species?) {
        chosen = chosen == rider ? nil : rider
        nextSpokenTick = 0
        let reading = RuleReadout(bus, selected: chosen)
        onReading?(reading, reduced)
    }

    #if DEBUG
        func qaTap(_ rider: Species?) {
            guard isolated, !entryHeld, !finished else { return }
            inspectRider(rider)
        }
    #endif

    var qaDragging: Bool { isolated && hand?.target != nil }
    #if targetEnvironment(simulator)
        func tourAdvance(to tick: Int) {
            guard isolated, profileClock == nil, tick <= bus.stage.duration else { return }
            while bus.tick < tick && !bus.ended { session.dispatch([]) }
        }
    #endif

    func qaFrame(_ lift: Lift?, solution: [Move] = []) {
        guard isolated else { return }
        hand = lift
        chosen = lift?.rider
        for move in solution {
            session.dispatch([.drop(move.mover, move.to)])
            for _ in 0..<90 {
                if bus.swaps.isEmpty && bus.buffered.isEmpty { break }
                session.dispatch([])
            }
        }
        redraw()
    }
}
