#if DEBUG || targetEnvironment(simulator)
    import SpriteKit
    import UIKit

    extension RideController {
        /// Launch in the QA tour's isolated session. Never add synthetic
        /// riders to the campaign, its graph, or the player's progress.
        func runStressRoom(_ documents: URL) {
            guard tour, game.isolated, let canvas = view as? SKView,
                let concert = stages.last(where: { $0.venue == .concert })
            else { return }
            let entry = ClarityTiming.begin("Stage entry")
            presentPage(.stage(concert.id))
            let args = ProcessInfo.processInfo.arguments
            let requested = args.firstIndex(of: "-stressSeconds").flatMap {
                args.dropFirst($0 + 1).first.flatMap(Int.init)
            }
            game.sound.configure(sound: true, music: true)
            let crowd = StressRoom(size: canvas.bounds.size)
            crowd.scaleMode = .resizeFill
            crowd.duration = Double(min(300, max(5, requested ?? 300)))
            crowd.prepare(game.bus, play: game.cabin.playFrame, documents: documents)
            crowd.read = game.onReading
            crowd.call = { [weak self] in self?.game.sound.cue($0) }
            crowd.finished = { [weak self] in self?.game.sound.pause() }
            // This replaces an existing Concert scene. Let its first visible
            // frame and UIKit layers commit before attaching the crowd.
            // Stress sampling still starts on its very first SKScene update.
            afterProfileEntry(rendered: true) { [weak self, weak canvas] in
                guard let self, let canvas else { return }
                let display = ClarityTiming.begin("Concert handoff")
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                // Detach the outgoing graph in its own transaction. Replacing
                // a live graph directly can defer removal to the first draw
                // of the next scene. Keep the view, renderer and audio owner.
                canvas.presentScene(nil)
                crowd.bindArtwork()
                CATransaction.setCompletionBlock {
                    DispatchQueue.main.async {
                        display.end()
                        canvas.presentScene(crowd)
                        entry.end()
                        ClarityTiming.isPlaying = true
                        Art.playing = true
                    }
                }
                self.note.layoutIfNeeded()
                self.note.layer.displayIfNeeded()
                self.completionTicket.layer.displayIfNeeded()
                CATransaction.commit()
            }
        }
    }

    /// A full SpriteKit scene with the campaign's textures, bubbles, note,
    /// completion ticket and audio. Only the 200 projected anchors are synthetic.
    private final class StressRoom: SKScene {
        private struct Pair: Encodable {
            let selection, sample, phase, before, after: Int
        }

        private struct Report: Encodable {
            let stamps: [FrameStamp]
            let pairs: [Pair]
            let riders, signs, layouts, selections, voiceRequests: Int
            let seconds, warmup: Double
            let frameMS, layoutUS: [Double]
        }
        var read: ((RuleReadout, Bool) -> Void)?
        var call: ((String) -> Void)?
        var finished: (() -> Void)?
        var duration: Double = 300
        private let cache = SignCache()
        private let warmup = 2.0
        private var crowd = [SKSpriteNode]()
        private var wishes = [RiderBubble]()
        private var lines = [[RuleLine]]()
        private var readings = [RuleReadout]()
        private var anchors = [SignAnchor]()
        private var destination: URL?
        private var start: Double?
        private var previous: Double?
        private var measuringFrom: Double?
        private var stamps = [FrameStamp]()
        private var pairs = [Pair]()
        private var frames = [Double]()
        private var costs = [Double]()
        private var selections = 0
        private var voiceRequests = 0
        private var phase = -1
        private var visible = 0

        func prepare(_ room: State, play: CGRect, documents: URL) {
            destination = documents
            backgroundColor = Art.shadow
            let floor = SKNode()
            floor.setScale(min(play.width / 1600, play.height / 860))
            floor.position = CGPoint(
                x: play.midX - 800 * floor.xScale, y: size.height - play.midY - 430 * floor.yScale)
            addChild(floor)
            let cast = room.stage.cast
            readings = cast.map { RuleReadout(room, selected: $0) }
            for i in 0..<200 {
                let rider = cast[i % cast.count]
                let art = Prewarm.castTexture(rider, smiling: true)
                let sprite = SKSpriteNode(texture: art)
                sprite.size = CGSize(width: 48, height: 48)
                floor.addChild(sprite)
                crowd.append(sprite)
                if i < 48 {
                    let wish = RiderBubble()
                    floor.addChild(wish.node)
                    wishes.append(wish)
                    lines.append(readings[i % cast.count].signs(for: rider, mode: .always))
                }
            }
        }

        /// Bind the existing preloaded rim, icon and badge textures to the
        /// detached graph. No SpriteKit updates, placements, input or audio
        /// occur here. Every sign is still drawn and animated on frame zero.
        func bindArtwork() {
            let span = ClarityTiming.begin("Stress sign binding")
            defer { span.end() }
            for (i, sign) in wishes.enumerated() {
                sign.show(lines[i], time: 0, reduced: false)
            }
        }

        private var phases = ClarityTiming.ScenePhases()

        override func didEvaluateActions() {
            super.didEvaluateActions()
            phases.afterActions()
        }

        override func didFinishUpdate() {
            super.didFinishUpdate()
            phases.finish()
        }

        override func update(_ currentTime: TimeInterval) {
            guard let destination, !readings.isEmpty else { return }
            if start == nil { start = currentTime }
            let t = currentTime - (start ?? currentTime)
            stamps.append(FrameStamp(currentTime, tick: Int(t * Double(Ride.hz))))
            ClarityTiming.beginFrame(stamps[stamps.count - 1])
            let span = ClarityTiming.begin("Stress update", phase: true)
            defer {
                span.end()
                phases.afterUpdate()
            }
            let step = Int(t * 2)
            let changed = phase != step
            if changed {
                phase = step
                let offset = phase % 2
                anchors = crowd.indices.map { i in
                    SignAnchor(
                        x: (i % 20) * 80 + 40 + offset, foot: (i / 20) * 86 + 80,
                        height: 48, count: i < lines.count ? lines[i].count : 0)
                }
                read?(readings[phase % readings.count], false)
                selections += 1
                if phase.isMultiple(of: 4) {
                    for name in Art.names { call?(name); voiceRequests += 1 }
                    call?("stamp")
                }
            }
            let prior = cache.recomputations
            let placement = ClarityTiming.begin("Stress layout")
            let before = DispatchTime.now().uptimeNanoseconds
            let boxes = cache.place(anchors, width: 1600, height: 860, size: 22)
            let micros = Double(DispatchTime.now().uptimeNanoseconds - before) / 1000
            placement.end()
            if changed {
                pairs.append(
                    Pair(
                        selection: selections, sample: stamps.count - 1, phase: phase,
                        before: prior, after: cache.recomputations))
            }
            for (i, rider) in crowd.enumerated() {
                let p = anchors[i]
                rider.position = CGPoint(
                    x: CGFloat(p.x), y: CGFloat(884 - p.foot) + 2 * sin(CGFloat(t) + CGFloat(i)))
            }
            visible = 0
            for (i, sign) in wishes.enumerated() {
                let box = boxes[i]
                sign.node.isHidden = box.area == 0
                if box.area > 0 { visible += 1 }
                sign.node.position = CGPoint(
                    x: CGFloat(box.x + box.width / 2), y: CGFloat(860 - box.y - box.height / 2))
                sign.show(lines[i], time: CGFloat(t), reduced: false)
            }
            guard t >= warmup else { return }
            if measuringFrom == nil { measuringFrom = currentTime }
            if let previous, currentTime > previous {
                frames.append((currentTime - previous) * 1000)
                costs.append(micros)
            }
            previous = currentTime
            guard let measuringFrom, currentTime - measuringFrom >= duration, !frames.isEmpty else { return }
            self.destination = nil
            Art.playing = false
            ClarityTiming.isPlaying = false
            finished?()
            let report = Report(
                stamps: stamps, pairs: pairs,
                riders: crowd.count, signs: visible, layouts: cache.recomputations, selections: selections,
                voiceRequests: voiceRequests, seconds: frames.reduce(0, +) / 1000, warmup: warmup,
                frameMS: frames, layoutUS: costs)
            do {
                try ClarityTiming.export(to: destination)
                try ClarityTiming.exportFrames(to: destination, stamps: stamps.count)
                try JSONEncoder().encode(report).write(
                    to: destination.appendingPathComponent("StressProfile.json"), options: .atomic)
            } catch {
                try? "FAIL \(error)".write(
                    to: destination.appendingPathComponent("TourReady.txt"), atomically: true, encoding: .utf8
                )
            }
        }
    }
#endif
