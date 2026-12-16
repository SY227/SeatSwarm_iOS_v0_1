import Foundation
import SeatCore

enum Route: String, Codable, CaseIterable {
    case solver, idle
}

struct CampaignError: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

struct StageRun: Codable, Equatable {
    let id: Int
    let venue: String
    let ticks: Int
    let happyTicks: Int
    let commits: Int
    let seed: UInt64
    let lastHash: String
    let allTicks: String
}

/// Both routes share the stage, seed and settings in each v2 fixture.
/// Only the input log changes. Nobody supplies a score to the simulator.
func runStage(_ stage: StageDefinition, route: Route, root: URL) throws -> StageRun {
    let prefix = String(format: "stages/%02d", stage.id)
    let bytes = try Data(contentsOf: root.appendingPathComponent(prefix + ".json"))
    guard Replay.validBytes(Array(bytes)) else {
        throw CampaignError("Invalid replay bytes for stage \(stage.id)")
    }
    let fixture = try JSONDecoder().decode(Replay.self, from: bytes)
    try fixture.validate(stage: stage)
    guard fixture.version == 2, fixture.stageId == stage.id, fixture.ticks == stage.duration,
        fixture.commitGuard, fixture.exteriorSystemic == true
    else {
        throw CampaignError("Stage \(stage.id) needs its complete guarded v2 recording")
    }
    let log: Replay
    if route == .solver {
        log = fixture
    } else {
        log = Replay(
            stage: stage, seed: fixture.seed, tuning: fixture.tuning, commitGuard: fixture.commitGuard,
            inputs: [],
            ticks: stage.duration)
    }
    let expected = log.hashes(stage: stage)
    guard expected.count == stage.duration else { throw CampaignError("Short replay for stage \(stage.id)") }
    var state = State(stage: stage, seed: log.seed, tuning: log.tuning, commitGuard: fixture.commitGuard)
    var index = 0, happy = 0
    let basis: UInt64 = 14695981039346656037
    let prime: UInt64 = 1099511628211
    var digest = basis, block = basis
    var checks = [String]()
    var resolved = state.happy
    while !state.ended {
        var events = [InputEvent]()
        while index < log.inputs.count, log.inputs[index].tick == state.tick + 1 {
            events.append(log.inputs[index].event)
            index += 1
        }
        state.advance(events)
        if state.disruption {
            if route == .solver && !resolved {
                throw CampaignError("Unsolved interval before stage \(stage.id), tick \(state.tick)")
            }
            resolved = false
        }
        if state.happy {
            happy += 1
            resolved = true
        }
        let value = state.hash
        guard state.violations().isEmpty, value == expected[state.tick - 1] else {
            throw CampaignError("State mismatch in \(route.rawValue), stage \(stage.id), tick \(state.tick)")
        }
        digest = (digest ^ value) &* prime
        block = (block ^ value) &* prime
        if state.tick % Ride.hz == 0 || state.ended {
            checks.append(String(block, radix: 16))
            block = basis
        }
    }
    guard index == log.inputs.count, happy == state.metrics.happyTicks else {
        throw CampaignError("Input or happiness accounting mismatch at stage \(stage.id)")
    }
    if route == .solver {
        let reference = try String(
            contentsOf: root.appendingPathComponent(prefix + ".hashes"), encoding: .utf8)
        guard resolved, checks == reference.split(separator: "\n").map(String.init) else {
            throw CampaignError("Invalid stage witness or changed hashes at stage \(stage.id)")
        }
    } else if state.metrics.committed != 0 {
        throw CampaignError("Idle route moved a rider at stage \(stage.id)")
    }
    return StageRun(
        id: stage.id, venue: stage.venue.rawValue, ticks: state.tick, happyTicks: happy,
        commits: state.metrics.committed, seed: state.seed, lastHash: String(state.hash, radix: 16),
        allTicks: String(digest, radix: 16))
}
