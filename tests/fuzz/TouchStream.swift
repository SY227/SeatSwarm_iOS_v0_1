import Foundation
import XCTest
import StageIO

@testable import SeatCore

/// Inputs come from a second seeded stream, never the simulated world.
struct TouchStream {
    var random: RNG

    init(seed: UInt64) { random = RNG(seed: seed ^ 0xB177_EA5E_09A7) }

    mutating func events(for state: State) -> [InputEvent] {
        let start = state.tick + 1
        let tuning = state.tuning
        if let swap = state.swaps.first {
            let age = start - swap.released
            let nearConfirm = abs(age - tuning.confirmTicks) <= 1
            let nearCancel = abs(age - tuning.cancelTicks) <= 1
            let nearBuffer = abs(age - (tuning.animTicks - tuning.bufferTicks)) <= 1
            let who = swap.move.mover
            if nearConfirm && random.next(3) == 0 {
                return random.next(2) == 0
                    ? [.confirm(who)] : [.retarget(who, SeatID(random.next(state.graph.count)))]
            }
            if nearCancel && random.next(4) == 0 { return [.cancel(who)] }
            if nearBuffer && random.next(3) == 0 {
                return [.drop(animals[random.next(animals.count)], swap.move.to)]
            }
        }
        guard random.next(7) == 0 else { return [] }
        var events: [InputEvent] = []
        for _ in 0...(random.next(5) == 0 ? 2 : 0) {
            let who = animals[random.next(animals.count)]
            let seat = SeatID(random.next(state.graph.count))
            switch random.next(16) {
            case 0: events += [.cancel(who), .confirm(who)]
            case 1: events.append(.outside)
            case 2: events.append(.undo)
            case 3: events.append(.retarget(who, seat))
            case 4: events += [.drop(who, seat), .drop(who, SeatID(random.next(state.graph.count)))]
            default: events.append(.drop(who, seat))
            }
        }
        return events
    }
}

final class GeneratedTests: XCTestCase {
    func testSeededStreams() throws {
        let rides = deep ? 6 : 1
        for flag in flags {
            for index in 0..<rides {
                let seed = UInt64(227 + 7_919 * index)
                var state = State(seed: seed, commitGuard: flag)
                var driver = TouchStream(seed: seed)
                var log: [Command] = []
                while state.tick < State.duration {
                    let inputs = driver.events(for: state)
                    log += inputs.map { Command(tick: state.tick + 1, event: $0) }
                    let before = state
                    state.advance(inputs)
                    if let failure = Audit.check(before, state) {
                        let path = try Counterexample.save(state, failure: failure, log: log)
                        XCTFail("\(failure) at \(seed):\(state.tick) guard=\(flag). Saved \(path)")
                        return
                    }
                }
                XCTAssertGreaterThan(state.metrics.committed, 0)
            }
        }
        print("Audited \(rides * State.duration) generated transitions per guard setting")
    }
}

/// Keep tick spacing fixed during delta debugging. Bound the work on a long
/// trace so a failing gate still produces an artifact promptly.
enum Counterexample {
    static func save(_ state: State, failure: String, log: [Command]) throws -> String {
        func reproduces(_ events: [Command]) -> Bool {
            var probe = State(
                stage: state.stage, seed: state.seed, tuning: state.tuning, commitGuard: state.commitGuard,
                exteriorSystemic: state.exteriorSystemic)
            var cursor = 0
            while probe.tick < state.tick {
                let start = cursor
                while cursor < events.count && events[cursor].tick == probe.tick + 1 { cursor += 1 }
                let prior = probe
                probe.advance(events[start..<cursor].map(\.event))
                if let found = Audit.check(prior, probe) { return failure == found }
            }
            return false
        }
        var reduced = log
        var length = reduced.count
        var budget = 96
        while length > 0 && budget > 0 {
            var start = 0
            while start < reduced.count && budget > 0 {
                var trial = reduced
                trial.removeSubrange(start..<min(start + length, trial.count))
                if reproduces(trial) { reduced = trial } else { start += length }
                budget -= 1
            }
            length /= 2
        }
        let replay: Replay
        if state.stage.id != 0 {
            replay = Replay(
                stage: state.stage, seed: state.seed, tuning: state.tuning, commitGuard: state.commitGuard,
                inputs: reduced, ticks: state.tick, exteriorSystemic: state.exteriorSystemic)
        } else {
            replay = Replay(
                seed: state.seed, tuning: state.tuning, commitGuard: state.commitGuard,
                inputs: reduced, ticks: state.tick)
        }
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("replays/seeds", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent(
            "property-\(state.stage.id)-\(state.seed)-\(state.commitGuard)-\(state.tick).json")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(replay).write(to: file, options: .atomic)
        return file.path
    }
}
