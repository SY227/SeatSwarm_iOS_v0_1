// Appended to RideController.swift only in a disposable Release simulator build.
// Swift controls the input stream. SpriteKit and the production audio queue own the clocks.
#if targetEnvironment(simulator)
extension RideController {
    func profileSoundtrack(_ name: String, at folder: URL) {
        Task { @MainActor in
            do {
                try await self.runSoundtrackProfile(name, at: folder)
            } catch {
                try? "FAIL \(error)".write(to: folder.appendingPathComponent("TourReady.txt"),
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
                      }) else { continue }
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
        let trace = Trace(name: name, stage: stage.id, seed: game.bus.seed, events: events,
                          ticks: game.bus.tick, committed: game.bus.metrics.committed,
                          remaining: game.rushClock?.remainingTicks ?? -1, solved: game.bus.happy,
                          stamps: stamps)
        try ClarityTiming.export(to: folder)
        try ClarityTiming.exportFrames(to: folder, stamps: stamps.count)
        try JSONEncoder().encode(trace).write(to: folder.appendingPathComponent("Profile.json"), options: .atomic)
    }
}
#endif
