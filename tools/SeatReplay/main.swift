import Foundation
import SeatCore
import StageIO

let root = URL(fileURLWithPath: "replays/golden", isDirectory: true)
let args = Array(CommandLine.arguments.dropFirst())

func demo(_ seed: UInt64, guarded: Bool) -> Replay {
    var state = State(seed: seed, commitGuard: guarded)
    var actions = [Command]()
    var next = 240
    while !state.ended {
        let t = state.tick + 1
        var events = [InputEvent]()
        if t == 60 { events = [.drop(.owl, SeatID(6))] }
        if t == 72 { events = [.cancel(.owl)] }
        if t == 108 { events = [.outside] }
        if t == 330 { events = [.undo]; next = 480 }
        if t == next {
            next = Int.max
            if let first = Solver.path(state)?.first {
                events = [.drop(first.mover, first.to)]
                next = t + 180
            }
        }
        actions += events.map { Command(tick: t, event: $0) }
        state.advance(events)
        if state.disruption { next = t + 150 }
    }
    return Replay(seed: seed, tuning: state.tuning, commitGuard: guarded, inputs: actions, ticks: state.tick)
}

func read(_ file: URL) throws -> Replay {
    let payload = try Data(contentsOf: file)
    guard Replay.validBytes(Array(payload)) else { throw Validation.input }
    let data = try JSONDecoder().decode(Replay.self, from: payload)
    return data
}

func trace(
    _ run: Replay, _ label: String, _ record: Bool = false, _ check: Bool = false,
    stage: StageDefinition? = nil, oldMask: [Int] = [], prior: StageDefinition? = nil
) throws {
    try run.validate(stage: stage)
    let hashes = run.hashes(stage: stage, oldMask: oldMask, prior: prior)
    guard hashes == run.hashes(stage: stage, oldMask: oldMask, prior: prior), hashes.count == run.ticks else {
        throw Validation.input
    }
    if let stage, record || check {
        let witness = try validateWitness(run, stage: stage, expected: hashes)
        print("Stage \(stage.id) • \(stage.venue.rawValue) • swaps by interval \(witness)")
    }
    let traceValues = stage == nil ? hashes : blockHashes(hashes)
    let text = traceValues.map { String($0, radix: 16) }.joined(separator: "\n") + "\n"
    let log = root.appendingPathComponent(label + ".hashes")
    if record {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(run).write(to: root.appendingPathComponent(label + ".json"), options: .atomic)
        try text.write(to: log, atomically: true, encoding: .utf8)
    }
    if check {
        let stored = try String(contentsOf: log, encoding: .utf8)
        guard stored == text else {
            let mismatch = zip(stored.split(separator: "\n"), text.split(separator: "\n")).enumerated().first
            { $0.element.0 != $0.element.1 }
            let index = mismatch?.offset ?? min(stored.split(separator: "\n").count, traceValues.count)
            print(
                "Hash mismatch for \(label) at block beginning tick \(index * (stage == nil ? 1 : Ride.hz) + 1)"
            )
            throw Validation.input
        }
    }
    print(
        "\(label) • seed \(run.seed) • \(run.ticks) ticks • \(run.inputs.count) inputs • hash \(String(hashes.last ?? 0,radix:16))"
    )
}

do {
    switch args.first {
    case "--record":
        try trace(demo(227, guarded: true), "ride", true)
        try trace(demo(419, guarded: false), "free", true)
        try trace(Replay(seed: 0, tuning: Tuning(), commitGuard: true, inputs: [], ticks: 0), "empty", true)
    case "--check":
        for label in ["ride", "free", "empty"] {
            try trace(read(root.appendingPathComponent(label + ".json")), label, false, true)
        }
    case "--record-stages", "--check-stages":
        guard args.count <= 2 else { throw Validation.input }
        try stageGoldens(args.count == 2 ? args[1] : "all", record: args.first == "--record-stages")
    case "--file":
        guard args.count == 2 else { throw Validation.input }
        let run = try read(URL(fileURLWithPath: args[1]))
        if let id = run.stageId {
            if let stage = try StageCatalog.load().first(where: { $0.id == id }),
                stage.fingerprint == run.stageHash
            {
                if run.handoffTick != nil {
                    let file = URL(fileURLWithPath: "content/routes-v05.json")
                    guard let legacy = try StageCatalog.archiveV5(at: file)[id] else {
                        throw Validation.input
                    }
                    try trace(run, "local", stage: stage, oldMask: legacy.mask, prior: legacy.stage)
                } else {
                    try trace(run, "local", stage: stage)
                }
            } else {
                let file = URL(fileURLWithPath: "content/routes-v05.json")
                guard let prior = try StageCatalog.archiveV5(at: file)[id] else { throw Validation.input }
                try trace(run, "local", stage: prior.stage, oldMask: prior.mask)
            }
        } else {
            try trace(run, "local")
        }
    case "--seed":
        guard args.count == 2, let seed = UInt64(args[1]) else { throw Validation.input }
        try trace(demo(seed, guarded: true), "solver")
    default:
        print(
            "SeatReplay --check | --check-stages [all|bus|ID] | --file path | --seed 227 | --record | --record-stages [all|bus|ID]"
        )
        exit(2)
    }
} catch {
    print("Replay rejected: \(error)")
    exit(1)
}
