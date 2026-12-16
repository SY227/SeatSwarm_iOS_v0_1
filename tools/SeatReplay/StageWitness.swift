import Foundation
import SeatCore
import StageIO

enum WitnessFailure: Error {
    case noPlan(stage: Int, tick: Int)
    case missedWindow(stage: Int, start: Int, end: Int)
    case invalidTrace(stage: Int, tick: Int)
    case boundaryCount(stage: Int, expected: Int, actual: Int)
}

/// Build a witness with real drops. A legal projection alone cannot prove that the
/// seats finish moving before the next event, or that the input buffer accepts a drag.
func solve(_ stage: StageDefinition, seed: UInt64 = 227) throws -> Replay {
    var s = State(stage: stage, seed: seed)
    var commands: [Command] = []
    var plan: [Move] = []
    var next = Ride.hz
    while !s.ended {
        let tick = s.tick + 1
        var actions: [InputEvent] = []
        if !s.happy && tick >= next && s.swaps.isEmpty && s.buffered.isEmpty {
            if plan.isEmpty { plan = Solver.path(s, depth: 4) ?? [] }
            guard let move = plan.first else { throw WitnessFailure.noPlan(stage: stage.id, tick: tick) }
            plan.removeFirst()
            let drop = InputEvent.drop(move.mover, move.to)
            commands.append(Command(tick: tick, event: drop))
            actions.append(drop)
            next = tick + Ride.hz
        }
        s.advance(actions)
        if s.disruption {
            plan.removeAll(keepingCapacity: true)
            next = tick + Ride.hz
        }
    }
    return Replay(
        stage: stage, seed: seed, tuning: s.tuning, commitGuard: s.commitGuard, inputs: commands,
        ticks: s.tick)
}

/// Check each tick against direct stepping as well as a second decode-and-play pass.
func validateWitness(_ log: Replay, stage: StageDefinition, expected: [UInt64]) throws -> [Int] {
    guard log.ticks == stage.duration, log.stageId == stage.id, log.commitGuard,
        expected.count == log.ticks
    else { throw Validation.input }
    var state = State(stage: stage, seed: log.seed, tuning: log.tuning, commitGuard: log.commitGuard)
    var start = 0
    var index = 0
    var baseline = 0
    var route = [state.happy ? 0 : -1]
    while !state.ended {
        var actions: [InputEvent] = []
        while index < log.inputs.count, log.inputs[index].tick == state.tick + 1 {
            actions.append(log.inputs[index].event)
            index += 1
        }
        state.advance(actions)
        guard state.violations().isEmpty, state.hash == expected[state.tick - 1] else {
            throw WitnessFailure.invalidTrace(stage: stage.id, tick: state.tick)
        }
        if state.disruption {
            guard route.last != -1 else {
                throw WitnessFailure.missedWindow(stage: stage.id, start: start, end: state.tick)
            }
            route.append(-1)
            baseline = state.metrics.committed
            start = state.tick
        }
        if state.happy && route.last == -1 { route[route.count - 1] = state.metrics.committed - baseline }
    }
    if route.last == -1 {
        throw WitnessFailure.missedWindow(stage: stage.id, start: start, end: state.tick)
    }
    let changes = Set(stage.timeline.map(\.at) + stage.events.map(\.at)).filter { $0 > 0 }
    guard route.count == changes.count + 1 else {
        throw WitnessFailure.boundaryCount(stage: stage.id, expected: changes.count, actual: route.count - 1)
    }
    return route
}

/// Store independent one-second digests, covering every tick while keeping the
/// fixtures small. A changed digest localizes a regression to a 60-tick block.
func blockHashes(_ hashes: [UInt64]) -> [UInt64] {
    stride(from: 0, to: hashes.count, by: Ride.hz).map { i in
        hashes[i..<min(i + Ride.hz, hashes.count)].reduce(UInt64(14695981039346656037)) {
            ($0 ^ $1) &* 1099511628211
        }
    }
}

func stageGoldens(_ filter: String, record: Bool) throws {
    let stages = try StageCatalog.load().filter {
        filter == "all" || $0.venue.rawValue == filter || String($0.id) == filter
    }
    guard !stages.isEmpty else { throw Validation.input }
    if record {
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("stages"), withIntermediateDirectories: true)
    }
    for stage in stages {
        let label = String(format: "stages/%02d", stage.id)
        let log = try record ? solve(stage) : read(root.appendingPathComponent(label + ".json"))
        try trace(log, label, record, !record, stage: stage)
    }
    print("Stage replay count \(stages.count)")
}
