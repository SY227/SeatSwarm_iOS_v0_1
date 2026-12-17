import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class ReadingPreviewTests: XCTestCase {
    private struct Corpus: Decodable {
        let baseline: String
        let samples: [Example]
    }
    private struct Example: Decodable {
        let stage, tick: Int
        let reason: String
        let guardOn: Bool
        let seed: UInt64
        let rider: Species
        let seat, oldNumber, actual: Int
    }

    /// Count committed seating directly, independent of RuleReadout and score.
    private func count(_ room: State) -> Int {
        room.stage.cast.filter { who in
            room.seating.seat(of: who) != nil
                && room.rules(who).allSatisfy { !$0.need || room.satisfied($0.preference, for: who) }
        }.count
    }

    func testRecreatedPreviewCounterexamples() throws {
        let path = StageFixtures.root.appendingPathComponent("replays/seeds/preview-v04.json")
        let corpus = try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: path))
        XCTAssertEqual(corpus.baseline, "32f746d")
        XCTAssertEqual(corpus.samples.count, 145)
        let archive = StageFixtures.root.appendingPathComponent("content/routes-v05.json")
        let rooms = try StageCatalog.archiveV5(at: archive)
        var last = 0, drift = 0, oldMismatches = 0
        for example in corpus.samples {
            let (stage, mask) = try XCTUnwrap(rooms[example.stage])
            var room = State(stage: stage, seed: example.seed, commitGuard: example.guardOn)
            room.archived = ReplayRules(guarded: example.guardOn, mask: mask)
            room.waitTicks(example.tick)
            let seat = SeatID(example.seat)
            let before = try XCTUnwrap(room.projected(example.rider, to: seat))
            // Recreate the v0.4 strategy, which treated every legal projection
            // as a guarantee even across a scenery change or hard deadline.
            let legacy = count(before)
            let note = RuleReadout(room, selected: example.rider, target: seat, inFlight: true)
            let context = "Stop \(stage.id), seed \(room.seed), tick \(room.tick)"
            XCTAssertEqual(example.oldNumber, legacy, context)
            XCTAssertNil(note.previewHappy, context)
            if example.reason == "stopEnding" {
                XCTAssertEqual(note.preview, .uncertain(reason: .stopEnding), context)
                last += 1
            } else {
                XCTAssertEqual(example.reason, "exterior")
                XCTAssertFalse(example.guardOn)
                XCTAssertEqual(note.preview, .uncertain(reason: .exterior), context)
                drift += 1
            }
            room.advance([.drop(example.rider, seat)])
            room.waitTicks(room.tuning.animTicks)
            if example.reason == "exterior" {
                XCTAssertTrue(
                    room.lastCommits.contains { $0.mover == example.rider && $0.to == seat }, context)
            } else {
                XCTAssertTrue(room.ended, context)
                XCTAssertEqual(room.metrics.committed, 0, context)
            }
            let result = count(room)
            XCTAssertEqual(result, example.actual, context)
            if legacy != result { oldMismatches += 1 }
        }
        XCTAssertEqual(last, 123)
        XCTAssertEqual(drift, 22)
        XCTAssertEqual(oldMismatches, corpus.samples.count)
        print("INV-63 recreated \(oldMismatches) incorrect projections. \(last) endings, \(drift) exterior.")
    }

    func testINV64HorizonBoundaries() throws {
        let rooms = try StageCatalog.load()
        let stage = try XCTUnwrap(rooms.first { $0.timeline.count > 1 })
        let drift = stage.timeline[1].at
        var room = State(stage: stage, commitGuard: false)
        let span = room.tuning.confirmTicks + room.tuning.animTicks
        room.waitTicks(drift - span - 1)
        let (who, seat, _) = try firstPair(room)
        let exact = RuleReadout(room, selected: who, target: seat)
        XCTAssertNotNil(exact.previewHappy)
        XCTAssertEqual(exact.preview, .exact(count(try XCTUnwrap(room.projected(who, to: seat)))))
        for _ in 1...span {
            room.advance()
            let reading = RuleReadout(room, selected: who, target: seat)
            XCTAssertEqual(reading.preview, .uncertain(reason: .exterior))
            XCTAssertNil(reading.previewHappy)
            XCTAssertTrue(reading.lines.allSatisfy { $0.status == .pending && !$0.preview })
        }
        room.advance()
        XCTAssertNotNil(RuleReadout(room, selected: who, target: seat).previewHappy)
        room.waitTicks(stage.duration - span - room.tick)
        XCTAssertNotNil(RuleReadout(room, selected: who, target: seat).previewHappy)
        room.advance()
        XCTAssertEqual(
            RuleReadout(room, selected: who, target: seat).preview, .uncertain(reason: .stopEnding))
    }

    func testINV64ForcedDriftHonoursTheActiveTuning() throws {
        let file = try XCTUnwrap(StageFixtures.files.first)
        var raw = try StageFixtures.object(Data(contentsOf: file))
        let source = try XCTUnwrap(raw["timeline"] as? [[String: Any]])
        var drift = try XCTUnwrap(source.last)
        let fast = try Tuning(
            bufferTicks: 9, confirmTicks: 7, cancelTicks: 9, seatGraceTicks: 7, animTicks: 18)
        let slow = try Tuning(
            bufferTicks: 9, confirmTicks: 18, cancelTicks: 21, seatGraceTicks: 7, animTicks: 30)
        for tuning in [fast, slow] {
            // Preserve every preview distance without placing the synthetic
            // drift one tick from the tutorial silver threshold.
            let start = Ride.perCharTicks + Ride.hz
            let horizon = tuning.confirmTicks + tuning.animTicks
            for distance in [1, tuning.animTicks, horizon, horizon + 1] {
                drift["at"] = start + distance
                raw["timeline"] = [try XCTUnwrap(source.first), drift]
                let stage = try StageCatalog.decode(StageFixtures.bytes(raw))
                for guardOn in flags {
                    var room = State(stage: stage, tuning: tuning, commitGuard: guardOn)
                    room.waitTicks(start)
                    let seat = try XCTUnwrap(room.seating.seat(of: .owl))
                    let reading = RuleReadout(room, selected: .duckling, target: seat)
                    if distance <= horizon {
                        XCTAssertEqual(reading.preview, .uncertain(reason: .exterior))
                    } else {
                        room.advance([.drop(.duckling, seat)])
                        room.waitTicks(tuning.animTicks)
                        XCTAssertEqual(reading.preview, .exact(count(room)))
                    }
                }
            }
        }
    }

    func testStopAndBusyPrompts() throws {
        var classic = State(commitGuard: false)
        let (who, target, _) = try firstPair(classic)
        let event = try XCTUnwrap(classic.stage.events.first)
        let span = classic.tuning.confirmTicks + classic.tuning.animTicks
        XCTAssertEqual(RuleReadout(classic).preview, PreviewState.none)
        XCTAssertEqual(RuleReadout(classic, selected: who, target: SeatID(-1)).preview, PreviewState.none)
        XCTAssertEqual(
            RuleReadout(classic, selected: who, target: target, pendingInput: true).preview,
            .uncertain(reason: .pendingInput))
        var busy = classic
        busy.advance([.drop(who, target)])
        let (next, to, _) = try firstPair(busy)
        XCTAssertEqual(
            RuleReadout(busy, selected: next, target: to).preview, .uncertain(reason: .pendingInput))
        classic.waitTicks(event.at - span)
        let future = RuleReadout(classic, selected: who, target: target)
        XCTAssertEqual(future.preview, .uncertain(reason: .scheduled))
        XCTAssertNil(future.previewHappy)
    }

    func testINV70InstructionLivesUntilLanding() throws {
        let tutorial = try XCTUnwrap(StageCatalog.load().first { $0.isTutorial })
        var world = State(stage: tutorial)
        let line = "Drag Duckling to the seat beside Mum"
        world.waitTicks(Ride.hz * 6)
        let seat = try XCTUnwrap(world.seating.seat(of: .owl))
        XCTAssertEqual(RuleReadout(world).instruction, line)
        XCTAssertEqual(RuleReadout(world, selected: .duckling, target: seat).instruction, line)
        world.advance([.drop(.duckling, seat)])
        XCTAssertEqual(RuleReadout(world).instruction, line)
        world.advance([.cancel(.duckling)])
        XCTAssertEqual(RuleReadout(world).instruction, line)
        world.advance([.drop(.duckling, seat)])
        world.waitTicks(world.tuning.animTicks)
        XCTAssertEqual(world.metrics.committed, 1)
        XCTAssertNil(RuleReadout(world, selected: .duckling).instruction)
        XCTAssertNil(RuleReadout(State()).instruction)
    }

    func testINV62NewBusWishesAppearOnTheChecklist() throws {
        let rooms = try StageCatalog.load().filter { $0.venue == .bus }
        let lessons: [RuleGlyph] = [
            .near(.parentDuck), .avoid(.skunk), .window, .openView, .quiet, .alone, .freshAir,
        ]
        XCTAssertEqual(rooms.count, 8)
        for (stage, wish) in zip(rooms, lessons) {
            let note = RuleReadout(State(stage: stage))
            XCTAssertEqual(note.lines.first?.glyph, wish, "Stop \(stage.id)")
            XCTAssertFalse(try XCTUnwrap(note.lines.first).text.isEmpty)
            if stage.isTutorial { XCTAssertEqual(note.lines.last?.glyph, .company) }
        }
    }

    /// Run a seeded stream of real landings. Each exact result must both
    /// commit its advertised rider and match every affected must badge.
    func testINV63EveryNumberSurvivesTheLanding() throws {
        let requested = ProcessInfo.processInfo.environment["READOUT_SAMPLES"].flatMap(Int.init)
        let minimum = max(deep ? 100000 : 10000, requested ?? 0)
        let stages = try StageCatalog.load()
        XCTAssertEqual(stages.count, 48)
        guard !stages.isEmpty else { return XCTFail("No stages") }
        var seed: UInt64 = 7885
        var exact = 0, uncertain = 0, guarded = 0
        var batches = 0
        while exact < minimum {
            let previous = exact
            for stage in stages {
                for guardOn in flags {
                    seed &+= 1
                    var room = State(stage: stage, seed: seed, commitGuard: guardOn)
                    var random = RNG(seed: seed)
                    var history = [Command]()
                    while !room.ended {
                        let start = random.next(stage.cast.count)
                        var choice: (Species, SeatID)?
                        for i in stage.cast.indices {
                            let rider = stage.cast[(i + start) % stage.cast.count]
                            let offset = random.next(room.graph.count)
                            for j in room.graph.ids.indices {
                                let to = room.graph.ids[(j + offset) % room.graph.count]
                                if room.canMove(rider, to: to) {
                                    choice = (rider, to)
                                    break
                                }
                            }
                            if choice != nil { break }
                        }
                        guard let (rider, to) = choice else {
                            room.waitTicks(Ride.hz)
                            continue
                        }
                        let reading = RuleReadout(room, selected: rider, target: to, inFlight: true)
                        let input = InputEvent.drop(rider, to)
                        history.append(Command(tick: room.tick + 1, event: input))
                        room.advance([input])
                        room.waitTicks(room.tuning.animTicks)
                        switch reading.preview {
                        case .none: return XCTFail("Dropped a valid forecast")
                        case .uncertain:
                            uncertain += 1
                            XCTAssertNil(reading.previewHappy)
                        case .exact(let number):
                            let landed = room.lastCommits.contains { $0.mover == rider && $0.to == to }
                            let value = count(room)
                            guard landed && number == value else {
                                try saveFailure(room, history)
                                return XCTFail(
                                    "Stop \(stage.id), seed \(seed), tick \(room.tick), \(number) vs \(value)"
                                )
                            }
                            for who in stage.cast {
                                let lines = reading.signs(for: who, mode: .always)
                                for (rule, line) in zip(room.rules(who).filter(\.need), lines)
                                where line.preview {
                                    let met = room.satisfied(rule.preference, for: who)
                                    XCTAssertEqual(line.status, met ? .satisfied : .violated)
                                }
                            }
                            if guardOn { guarded += 1 }
                            exact += 1
                        }
                        room.waitTicks(random.next(12))
                    }
                }
            }
            guard exact > previous else { return XCTFail("No exact forecasts across all stops") }
            batches += 1
        }
        XCTAssertGreaterThan(guarded, 0)
        XCTAssertLessThan(guarded, exact)
        XCTAssertGreaterThan(uncertain, 0)
        print("INV-63 \(exact) exact previews (\(guarded) guarded), \(uncertain) uncertain, 0 mismatches.")
        print("Readout exercised \(batches) rounds of both guard settings on \(stages.count) stages.")
    }

    private func saveFailure(_ room: State, _ commands: [Command]) throws {
        let replay = Replay(
            stage: room.stage, seed: room.seed, tuning: room.tuning, commitGuard: room.commitGuard,
            inputs: commands, ticks: room.tick)
        let destination = StageFixtures.root.appendingPathComponent("replays/seeds/preview-\(room.seed).json")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(replay).write(to: destination, options: .atomic)
    }
}
