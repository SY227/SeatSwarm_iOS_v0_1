import UIKit
import SpriteKit

final class RideScene: SKScene {
    let cabin = Cabin()
    let sound = BusAudio()
    var preferences = Preferences()
    var onFinish: ((Int, Int) -> Void)?
    var measuring = false
    private(set) var frameSamples = [Double]()
    // Capture callback-to-callback intervals, including any delay across the
    // concert restart. The simulation caps lag independently of this clock.
    var profileClock: [Double]?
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
    private var lastMask: UInt64?
    private var fast = false
    private var lastFastAvailable = false
    private var pressed: CGFloat = 0
    private var manualHint: RideHint.Level?
    var canUndo: Bool { session.canUndo && !finished && playback == nil }
    private var taughtDrag = false
    private var previewDrag = false

    // Only the isolated simulator tour drives this gesture. Production moves
    // still pass through the input queue, guard, animations and scoring.
    func previewSwap() {
        guard isolated, bus.stage.isTutorial, let start = bus.seating.seat(of: .duckling),
            let end = bus.seating.seat(of: .owl), bus.canMove(.duckling, to: end)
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
        session.saveSnapshot(commands, pending: pending)
    }
    func restorePausedRide() -> Bool {
        guard !isolated, playback == nil, let saved = session.resumeSnapshot() else { return false }
        commands = saved.commands
        pending = saved.pending
        lastInteraction = bus.tick
        sound.setHappy(bus.happy)
        if cabin.ready { redraw() }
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
    private let onLift = UIImpactFeedbackGenerator(style: .light)
    private let onLand = UIImpactFeedbackGenerator(style: .soft)
    private var reduced: Bool { preferences.reduced || UIAccessibility.isReduceMotionEnabled }

    override func didMove(to view: SKView) {
        backgroundColor = Art.shadow
        if !cabin.ready {
            cabin.install(in: self)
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
        let replay = session.trace(commands)
        let summary = RideLog.Summary(
            signTrace: signTrace, seed: bus.seed, tick: bus.tick, finished: finished, counters: bus.metrics,
            recoveryTicks: recovery, finalHash: String(bus.hash, radix: 16),
            peakFrameMilliseconds: peakFrame, slowFrames: slowFrames,
            invariantViolations: session.invariantViolations)
        RideLog.save(replay, summary: summary)
    }
    func reset(
        seed: UInt64, tuning: Tuning = Tuning(), guarded: Bool = true, stage: StageDefinition? = nil,
        systemic: Bool? = nil
    ) {
        saveProgress()
        removeAction(forKey: "tourSwap")
        previewDrag = false
        taughtDrag = false
        cabin.root.childNode(withName: "tutorialEcho")?.removeFromParent()
        nextSpokenTick = 0
        signTrace.removeAll(keepingCapacity: true)
        lastMask = nil
        frameSamples.removeAll(keepingCapacity: true)
        playback = nil
        playbackIndex = 0
        session.start(
            stage ?? bus.stage, seed: seed, tuning: tuning, guarded: guarded,
            systemic: systemic ?? bus.exteriorSystemic)
        sound.enter(bus.stage.venue)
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
        if cabin.ready { redraw() }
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
    override func update(_ currentTime: TimeInterval) {
        if profileClock != nil { profileClock?.append(ProcessInfo.processInfo.systemUptime) }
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
        if entryHeld || cabin.isEstablishing {
            redraw()
            return
        }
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
        if let lastMask {
            let flips = (reading.satisfiedMask & ~lastMask).nonzeroBitCount
            if flips > 0 { sound.signsSatisfied(flips) }
        }
        lastMask = reading.satisfiedMask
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
        cabin.hint = nil
        if playback == nil && finger == nil && !cabin.isEstablishing && !finished,
            let hint = session.hint(
                idle: bus.tick - lastInteraction, enabled: preferences.hints, requested: manualHint != nil)?
                .showing(manualHint, idle: bus.tick - lastInteraction, tutorial: bus.stage.isTutorial),
            let from = bus.seating.seat(of: hint.rider)
        {
            let step = hint.level == .cause ? 1 : (hint.level == .trail ? 2 : 3)
            cabin.hint = (step, from.raw, hint.target?.raw ?? -1)
            if bus.stage.isTutorial && !taughtDrag && bus.metrics.committed == 0
                && bus.tick - lastInteraction >= 4 * Ride.hz, let end = hint.target
            {
                taughtDrag = true
                if !reduced { cabin.teachDrag(hint.rider, from: from, to: end) }
            }
        }
        cabin.draw(
            bus, lift: hand, focus: focus, time: runningTime, idle: bus.tick - lastInteraction,
            reduced: reduced)
        if bus.tick >= nextSpokenTick || bus.ended && nextSpokenTick <= bus.stage.duration {
            spoken.refresh(self, selected: chosen)
            nextSpokenTick = bus.tick + 12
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
        let beforeUndo = bus.metrics.undos
        session.dispatch(pending)
        pending.removeAll(keepingCapacity: true)
        sound.observe(bus)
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
            for m in bus.lastCommits { cabin.commit(m, tick: bus.tick, reduced: reduced) }
            if preferences.haptics && Ride.haptics && playback == nil {
                onLand.impactOccurred(intensity: 0.67)
            }
            sound.cue("land")
            nextVoice = bus.tick + 53
        } else if beforeUndo != bus.metrics.undos {
            sound.cue("breeze")
        }
        if oldHappy != bus.happy {
            sound.setHappy(bus.happy)
            if bus.happy {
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
            if !reduced { cabin.burst(at: Art.planCenter, celebrate: true) }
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
        cabin.root.childNode(withName: "tutorialEcho")?.removeFromParent()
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
        if tracking != nil { onLift.prepare() }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = finger, touches.contains(touch), !multi, let rider = tracking,
            let seat = bus.seating.seat(of: rider)
        else { return }
        let current = touch.location(in: cabin.root)
        if hand == nil {
            guard current.distance(to: origin) * cabin.root.xScale * cabin.zoom >= CGFloat(Ride.liftPoints)
            else { return }
            if preferences.haptics && Ride.haptics { onLift.impactOccurred(intensity: 0.55) }
            sound.cue("lift"); onLand.prepare()
            chosen = nil
        }
        let dx = (current.x - previous.x) * 1.45
        let dy = (current.y - previous.y) * 1.45
        push = CGVector(dx: max(-88, min(88, dx)), dy: max(-80, min(80, dy)))
        let within = view.map { cabin.playFrame.contains(touch.location(in: $0)) } ?? false
        let hit = within ? cabin.hit(current) : nil
        let target = hit.flatMap { bus.canMove(rider, to: $0) ? $0 : nil }
        let neutral = reduced ? 0 : (cabin.passenger(rider).height * 0.19)
        let y = cabin.feet(seat).y - origin.y + neutral
        hand = Lift(rider: rider, position: current.adding(0, max(-145, min(12, y))), target: target)
        previous = current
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
        if let who = retouch {
            guard let swap = bus.swaps.last(where: { $0.move.mover == who }) else { return }
            if target == swap.move.from || (hand == nil && target == nil) {
                pending.append(.cancel(who))
            } else if target == swap.move.to {
                pending.append(.confirm(who))
            } else if let target, bus.canMove(who, to: target) {
                pending.append(.retarget(who, target))
            } else {
                pending.append(.cancel(who))
            }
            chosen = nil
            return
        }
        if let hand {
            chosen = hand.rider
            guard let target else { pending.append(.outside); return }
            if bus.canMove(hand.rider, to: target) {
                cabin.dropped(hand.rider, vector: push)
                pending.append(.drop(hand.rider, target))
            }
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
                guard bus.canMove(source, to: seat) else { return false }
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
                signTrace.removeAll { $0.tick > bus.tick }
                endTime = nil
                lastMask = nil
                lastInteraction = bus.tick
                nextSpokenTick = 0
                accumulated = 0
                nextVoice = bus.tick + 60
                fast = false
                manualHint = nil
                if let chosen, bus.seating.seat(of: chosen) == nil { self.chosen = nil }
                cabin.reset()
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
