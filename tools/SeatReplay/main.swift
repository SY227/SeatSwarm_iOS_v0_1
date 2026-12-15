import Foundation
import SeatCore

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
    try data.validate()
    return data
}

func trace(_ run: Replay, _ label: String, _ record: Bool = false, _ check: Bool = false) throws {
    try run.validate()
    let hashes = run.hashes()
    guard hashes == run.hashes(), hashes.count == run.ticks else { throw Validation.input }
    let text = hashes.map { String($0, radix: 16) }.joined(separator: "\n") + "\n"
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
            print("Hash mismatch for \(label) at tick \((mismatch?.offset ?? hashes.count) + 1)")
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
    case "--file":
        guard args.count == 2 else { throw Validation.input }
        try trace(read(URL(fileURLWithPath: args[1])), "local")
    case "--seed":
        guard args.count == 2, let seed = UInt64(args[1]) else { throw Validation.input }
        try trace(demo(seed, guarded: true), "solver")
    default:
        print("SeatReplay --check | --file path | --seed 227 | --record")
        exit(2)
    }
} catch {
    print("Replay rejected: \(error)")
    exit(1)
}
