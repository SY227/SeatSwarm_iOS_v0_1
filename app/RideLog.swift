import Foundation

/// Nothing leaves the device. The latest ride and its measurements use separate files.
enum RideLog {
    private static let io = DispatchQueue(label: "ai.foxforgestudio.seats.local", qos: .utility)
    private static var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    struct SignSample: Encodable {
        let tick: Int
        let selected: Int?
        let satisfiedMask: UInt64
        let happy: Int
        let preview: Int?
    }
    struct Summary: Encodable {
        let signTrace: [SignSample]
        let seed: UInt64
        let tick: Int
        let finished: Bool
        let counters: Metrics
        let recoveryTicks: [Int?]
        let finalHash: String
        let peakFrameMilliseconds: Int
        let slowFrames: Int
        let invariantViolations: Int
    }
    static func save(_ replay: Replay, summary: Summary) {
        io.async {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let name = summary.finished ? "LastRide" : "CurrentRide"
                try encoder.encode(replay).write(
                    to: directory.appendingPathComponent(name + ".json"), options: .atomic)
                try encoder.encode(summary).write(
                    to: directory.appendingPathComponent(name + "-metrics.json"), options: .atomic)
            } catch { print("Seat log write failed", error) }
        }
    }
    static func route(for replay: Replay) throws -> StageDefinition {
        guard let id = replay.stageId else { return .legacy }
        guard let stage = try StageCatalog.load().first(where: { $0.id == id }) else {
            throw Validation.version
        }
        return stage
    }
    static func latest() throws -> Replay {
        let file = directory.appendingPathComponent("LastRide.json")
        let data = try Data(contentsOf: file)
        guard Replay.validBytes(Array(data)) else { throw Validation.input }
        let replay = try JSONDecoder().decode(Replay.self, from: data)
        let stage = try route(for: replay)
        try replay.validate(stage: stage)
        if replay.ticks != stage.duration {
            guard try RideRules.wasSettled(replay, stage: stage) else { throw Validation.input }
        }
        return replay
    }
    static func golden() throws -> Replay {
        guard let file = Bundle.main.url(forResource: "ride", withExtension: "json") else {
            throw Validation.version
        }
        let data = try Data(contentsOf: file)
        guard Replay.validBytes(Array(data)) else { throw Validation.input }
        let replay = try JSONDecoder().decode(Replay.self, from: data)
        try replay.validate()
        return replay
    }
    static func runQA(clean: Bool) {
        io.async {
            let result: String
            do {
                guard clean, let expected = Bundle.main.url(forResource: "ride", withExtension: "hashes")
                else {
                    throw Validation.input
                }
                let reference = try String(contentsOf: expected, encoding: .utf8)
                let run = try golden()
                let first = run.hashes()
                guard first.count == State.duration, first == run.hashes(),
                    first.map({ String($0, radix: 16) }).joined(separator: "\n") + "\n" == reference
                else {
                    throw Validation.version
                }
                result = "SEAT_QA_PASS \(first.count) \(String(first.last ?? 0,radix:16))"
            } catch { result = "SEAT_QA_FAILED \(error)" }
            print(result)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try? result.write(
                to: directory.appendingPathComponent("QA.txt"), atomically: true, encoding: .utf8)
        }
    }
}
