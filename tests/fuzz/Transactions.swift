import XCTest
import StageIO
@testable import SeatCore

/// Independent trials start at a real script cue. Branch the same legal drop
/// to isolate cancellation, retargeting, buffered input, undo, and recovery.
/// Never skip ticks or write private game state. A failing case is reproducible
/// from the matrix seed, mode, and trial number.
final class TransactionTests: XCTestCase {
    private struct Scenario {
        let state: State
        let at: Int
        let change: Change?
        let scene: Segment?
        let choices: [(Species, [SeatID])]
    }

    private func fixtures(_ flag: Bool) throws -> [Scenario] {
        var random = RNG(seed: 0xB_0A12_D1A6)
        var fixtures: [Scenario] = []
        for seed: UInt64 in 0..<32 {
            let confirm = 2 + random.next(17)
            let cancel = confirm + 1 + random.next(3)
            let tuning = try Tuning(
                bufferTicks: 2 + random.next(4), confirmTicks: confirm, cancelTicks: cancel,
                seatGraceTicks: random.next(14) + 1, animTicks: cancel + 8 + random.next(7),
                append: random.next(2) == 1)
            var bus = State(seed: seed, tuning: tuning, commitGuard: flag)
            for stop in Ride.events {
                bus.waitTicks(stop.at - Ride.telegraphTicks - bus.tick)
                let choices = animals.map { ($0, candidates(bus, moving: $0)) }.filter { $0.1.count >= 2 }
                guard !choices.isEmpty else { throw FixtureError.noPair }
                fixtures.append(
                    Scenario(state: bus, at: stop.at, change: stop.change, scene: nil, choices: choices))
            }
        }
        return fixtures
    }

    func testTransactionsAtUpcomingChanges() throws {
        // Trial 475 exposed a guard dead end at the dog stop on the original rules.
        let count = deep ? 100_000 : 512
        for flag in flags {
            var random = RNG(seed: 0xB_0A12_D1A6)
            let cases = try fixtures(flag)
            for trial in 0..<count {
                let sample = cases[random.next(cases.count)]
                if let issue = check(sample, &random) {
                    XCTFail(
                        "\(issue), guard=\(flag), trial=\(trial), seed=\(sample.state.seed), stop=\(sample.at)"
                    )
                    return
                }
            }
        }
        print("Checked \(count) generated transaction scenarios per guard setting")
    }

    func testCampaignTransactionBranches() throws {
        var random = RNG(seed: 0x514477)
        for stage in try StageCatalog.load() {
            for flag in flags {
                // Keep the busy-window boundary narrower than the final arc.
                let timing = try Tuning(
                    bufferTicks: 3, confirmTicks: Ride.confirmTicks,
                    cancelTicks: Ride.cancelTicks, seatGraceTicks: Ride.seatGraceTicks,
                    animTicks: Ride.animTicks)
                var world = State(stage: stage, tuning: timing, commitGuard: flag)
                for tick in StageFixtures.boundaries(stage).dropFirst() {
                    world.waitTicks(tick - Ride.telegraphTicks - world.tick)
                    let choices = stage.cast.map { ($0, candidates(world, moving: $0)) }
                        .filter { $0.1.count >= 2 }
                    if choices.isEmpty {
                        // A strict guard can leave one legal target per mover.
                        XCTAssertTrue(stage.cast.contains { !candidates(world, moving: $0).isEmpty })
                        continue
                    }
                    let fixture = Scenario(
                        state: world, at: tick,
                        change: stage.events.first { $0.at == tick }?.change,
                        scene: stage.timeline.first { $0.at == tick }, choices: choices)
                    for _ in 0..<(deep ? 8 : 1) {
                        if let issue = check(fixture, &random) {
                            return XCTFail("Stage \(stage.id), guard=\(flag), tick=\(tick), \(issue)")
                        }
                    }
                }
            }
        }
    }

    private func check(_ sample: Scenario, _ rng: inout RNG) -> String? {
        var start = sample.state
        let t = start.tuning
        let lead = sample.at - start.tick
        guard lead >= 90, start.warning == sample.change, start.upcoming == sample.scene else {
            return "INV-15 cue"
        }
        start.waitTicks(rng.next(lead - 2 * maxLatency))
        let (who, targets) = sample.choices[rng.next(sample.choices.count)]
        let index = rng.next(targets.count)
        let to = targets[index]
        let other = targets[(index + 1 + rng.next(targets.count - 1)) % targets.count]
        guard let from = start.seating.seat(of: who),
            let expected = start.projected(who, to: to)
        else { return "INV-08 illegal sample" }

        var pending = start
        pending.advance([.outside, .drop(who, from), .drop(who, to)])
        if let error = Audit.check(start, pending) { return error }
        guard pending.metrics.queued == 1, pending.swaps.first?.move.to == to else { return "INV-08 queue" }

        var confirmation = pending
        let offset = rng.next(3) - 1
        confirmation.waitTicks(t.confirmTicks + offset - 1)
        var retarget = confirmation
        confirmation.advance([.confirm(who)])
        retarget.advance([.retarget(who, other)])
        guard confirmation.swaps.first?.confirmed == (offset <= 0),
            retarget.swaps.first?.move.to == (offset <= 0 ? other : to)
        else { return "INV-09 confirm or retarget boundary" }

        var cancel = pending
        let edge = rng.next(3) - 1
        cancel.waitTicks(t.cancelTicks + edge - 1)
        cancel.advance([.cancel(who)])
        guard cancel.idle == (edge <= 0), cancel.seating == start.seating else { return "INV-07 cancel" }

        var busy = pending
        let delay = t.bufferTicks + rng.next(3) - 1
        busy.waitTicks(t.animTicks - delay - 1)
        guard
            let peer = animals.first(where: {
                $0 != who && $0 != start.seating.occupant(to) && start.seating.seat(of: $0) != nil
            })
        else { return "INV-11 missing peer" }
        busy.advance([.drop(peer, to)])
        guard busy.buffered == [peer], busy.swaps.first?.move.mover == who else { return "INV-11 preemption" }
        busy.waitTicks(delay)
        guard busy.seating == expected.seating,
            busy.metrics.expired == (delay > t.bufferTicks ? 1 : 0),
            busy.swaps.isEmpty == (delay > t.bufferTicks)
        else { return "INV-10 retry boundary" }

        var settled = pending
        settled.waitTicks(t.animTicks - 1)
        let before = settled
        settled.advance()
        if let error = Audit.check(before, settled) { return error }
        guard settled.seating == expected.seating, settled.metrics.committed == 1 else {
            return "INV-06 result"
        }
        var repeated = before
        repeated.advance()
        guard repeated.hash == settled.hash else { return "INV-12 replay" }
        for observer in animals {
            guard let anchor = start.seating.seat(of: observer),
                !Audit.inRadius(from, observer, anchor, start), !Audit.inRadius(to, observer, anchor, start)
            else { continue }
            if settled.satisfaction(observer) != start.satisfaction(observer) { return "INV-14 locality" }
        }
        var undo = settled
        undo.advance([.undo])
        guard undo.seating == start.seating, undo.moods == start.moods else { return "INV-16 undo" }

        settled.waitTicks(sample.at - settled.tick)
        guard settled.event == sample.change, settled.warning == nil else { return "INV-15 change" }
        if let expected = sample.scene, settled.exterior != expected { return "INV-32 scenery" }
        guard Audit.matchesReference(settled) else { return "INV-13 evaluation" }
        if !settled.happy {
            guard let plan = Solver.path(settled, happy: false), plan.count <= 3 else {
                return "INV-17 search"
            }
            var probe = settled
            for move in plan {
                guard let next = probe.projected(move.mover, to: move.to) else {
                    return "INV-17 invalid path"
                }
                probe = next
            }
            if probe.score <= settled.score { return "INV-17 no gain" }
        }
        return nil
    }
}
