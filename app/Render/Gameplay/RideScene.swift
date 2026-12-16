import UIKit
import SpriteKit

final class RideScene: SKScene {
    let cabin = Cabin()
    let sound = BusAudio()
    var preferences = Preferences()
    var onFinish: ((Int, Int) -> Void)?
    var measuring = false
    private(set) var frameSamples = [Double]()
    var isolated = false
    private var finished: Bool {
        if let playback { return bus.tick >= playback.ticks }
        return onFinish != nil ? session.finished : bus.ended
    }
    var awaitingAdvance: Bool { finished && onFinish != nil && playback == nil }
    var onFastAvailable: ((Bool) -> Void)?
    var onEntrySkipped: (() -> Void)?
    private var fast = false
    private var lastFastAvailable = false
    private var pressed: CGFloat = 0
    private var manualHint = false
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
        !finished && playback == nil && !cabin.isEstablishing && session.canFastForward
    }
    func speed(_ held: Bool) { fast = held && canSkipTime }
    func requestHint() { manualHint = true }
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
        guard !finished, !cabin.isEstablishing else { return }
        if gesture.state == .began { cancelTouch() }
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
    private var selectedTick = 0
    private var finger: UITouch?
    private var origin = CGPoint.zero
    private var previous = CGPoint.zero
    private var push = CGVector.zero
    private var tracking: Species?
    private var retouch: Species?
    private var startedWithSelection = false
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
        if !enabled { fast = false; cancelTouch() }
    }
    func saveProgress() {
        guard !isolated, playback == nil, bus.tick > 0 else { return }
        let replay = session.trace(commands)
        let summary = RideLog.Summary(
            seed: bus.seed, tick: bus.tick, finished: finished, counters: bus.metrics,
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
        nextSpokenTick = 0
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
        fast = false; lastFastAvailable = false; manualHint = false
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
        if cabin.isEstablishing {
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
        if bus.tick - selectedTick > 220 && hand == nil && !UIAccessibility.isVoiceOverRunning {
            chosen = nil
        }
        if canSkipTime != lastFastAvailable {
            lastFastAvailable = canSkipTime
            onFastAvailable?(lastFastAvailable)
        }
        cabin.peekRider = !multi && hand == nil && runningTime - pressed >= 0.30 ? tracking?.rawValue : nil
        cabin.hint = nil
        if playback == nil && finger == nil && !cabin.isEstablishing && !finished,
            let hint = session.hint(
                idle: bus.tick - lastInteraction, enabled: preferences.hints, requested: manualHint),
            let from = bus.seating.seat(of: hint.rider)
        {
            let step = hint.level == .cause ? 1 : (hint.level == .trail ? 2 : 3)
            cabin.hint = (step, from.raw, hint.target?.raw ?? -1)
        }
        cabin.draw(
            bus, lift: hand, focus: chosen, time: runningTime, idle: bus.tick - lastInteraction,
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
        if bus.disruption || !bus.lastCommits.isEmpty { manualHint = false }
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
                sound.cue("happy")
                if !reduced {
                    cabin.burst(at: Art.center.adding(-280, 35), celebrate: true)
                    cabin.burst(at: Art.center.adding(280, 35), celebrate: true)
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
            if !reduced { cabin.burst(at: Art.center, celebrate: true) }
            saveProgress()
        } else if bus.tick.isMultiple(of: 1800) {
            saveProgress()
        }
    }

    // A tap selects a passenger. A second tap, or a continuous drag, queues an exchange.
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
        if cabin.isEstablishing {
            cabin.skipEstablishing()
            onEntrySkipped?()
            return
        }
        if playback != nil { reset(seed: 227); return }
        manualHint = false
        lastInteraction = bus.tick
        pressed = runningTime
        if finger != nil || touches.count > 1 {
            multi = true
            hand = nil; tracking = nil; chosen = nil
            return
        }
        guard let touch = touches.first else { return }
        finger = touch
        multi = false
        origin = touch.location(in: cabin.root)
        previous = origin; push = .zero
        startedWithSelection = chosen != nil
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
        let hit = cabin.hit(current)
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
        let target = cabin.hit(point)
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
            chosen = nil
            guard let target else { pending.append(.outside); return }
            if bus.canMove(hand.rider, to: target) {
                cabin.dropped(hand.rider, vector: push)
                pending.append(.drop(hand.rider, target))
            } else if bus.seating.seat(of: hand.rider) != target && !bus.seating.locked(target) {
                // A gesture over a guarded seat settles in place, without a false flight.
                chosen = hand.rider; selectedTick = bus.tick
            }
        } else if startedWithSelection, let source = chosen, let target {
            if bus.canMove(source, to: target) {
                pending.append(.drop(source, target))
                chosen = nil
            } else {
                chosen = source == tracking ? nil : tracking
                selectedTick = bus.tick
            }
        } else {
            chosen = tracking
            selectedTick = bus.tick
            lastInteraction = bus.tick
            if let chosen {
                sound.cue(bus.concern(chosen) == nil ? "lift" : Art.names[chosen.rawValue])
            }
        }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { cancelTouch() }
    func chooseSpoken(_ seat: SeatID) -> Bool {
        if awaitingAdvance || cabin.isEstablishing { return false }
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
            selectedTick = bus.tick
        }
        lastInteraction = bus.tick
        nextSpokenTick = 0
        return true
    }
    func refreshAccess() { if cabin.ready { spoken.refresh(self, selected: nil) } }
    func undo() {
        if playback == nil && !finished && !cabin.isEstablishing {
            cancelTouch()
            pending.append(.undo)
        }
    }
    private func cancelTouch() {
        cabin.peekRider = nil
        finger = nil; hand = nil; tracking = nil; retouch = nil; multi = false
        chosen = nil
    }
}
