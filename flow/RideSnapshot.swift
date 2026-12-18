import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Keep the replay and the released inputs waiting for the next tick separate.
/// The exact tick, seat layout, scenery phase and seed-derived offset must all
/// match before any of the reconstructed values are installed by the app.
public struct RideSnapshot {
    public static let byteLimit = 16_000_000
    public var needsArchive: Bool { payload.trace.needsArchive }
    public var stageID: Int? { payload.trace.stageId }
    public var undos: Int? { payload.undos }
    public var earnedRipple: Bool? { payload.earnedRipple }
    private let payload: Payload

    private struct Payload: Codable {
        let version: Int
        let trace: Replay
        let pending: [InputEvent]
        let seats: UInt64
        let phase: Int
        let waveIndex: Int
        let scenicOffset: Int
        let stateHash: UInt64
        // Omit defaults to retain byte-identical checksums on older saves.
        let undos: Int?
        let earnedRipple: Bool?
    }
    private struct Envelope: Codable {
        let payload: Payload
        let checksum: UInt64
    }

    // A stop and a scenery change at the same tick form a single wave.
    private static func waveIndex(_ room: State) -> Int {
        let stopOnly = room.stage.events.filter { stop in
            stop.at <= room.tick && !room.stage.timeline.contains { $0.at == stop.at }
        }
        return room.phase + stopOnly.count
    }

    private static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    private static func checksum(_ value: Payload) throws -> UInt64 {
        try encode(value).reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }

    public static func capture(
        _ room: State, trace: Replay, pending: [InputEvent] = [], undos: Int = 0, earnedRipple: Bool = false
    ) throws -> Data {
        guard undos >= 0 else { throw Validation.input }
        guard room.stage.id != 0, !room.ended, room.tick == trace.ticks, pending.count <= 1024 else {
            throw Validation.input
        }
        try trace.validate(stage: room.stage)
        let payload = Payload(
            version: 1, trace: trace, pending: pending, seats: room.seating.key, phase: room.phase,
            waveIndex: waveIndex(room), scenicOffset: room.scenicOffset, stateHash: room.hash,
            undos: undos > 0 ? undos : nil, earnedRipple: earnedRipple ? true : nil)
        let data = try encode(Envelope(payload: payload, checksum: checksum(payload)))
        guard data.count <= byteLimit else { throw Validation.input }
        return data
    }

    public static func decode(_ data: Data) throws -> RideSnapshot {
        guard data.count <= byteLimit, Replay.validBytes(Array(data)) else { throw Validation.input }
        let record = try JSONDecoder().decode(Envelope.self, from: data)
        guard record.payload.version == 1, record.payload.trace.version == 2,
            record.payload.pending.count <= 1024, (record.payload.undos ?? 0) >= 0,
            try encode(record) == data, try checksum(record.payload) == record.checksum
        else { throw Validation.version }
        return RideSnapshot(payload: record.payload)
    }

    public func restore(
        stage: StageDefinition, prior: StageDefinition? = nil, oldMask: [Int] = []
    ) throws -> (
        room: State, rules: RideRules, commands: [Command], pending: [InputEvent], history: RideHistory
    ) {
        let source = payload.trace.wasV5 ? (prior ?? stage) : stage
        guard source.id == stage.id else { throw Validation.version }
        for event in payload.pending {
            switch event {
            case .drop(_, let seat), .retarget(_, let seat):
                guard source.graph.contains(seat) else { throw Validation.input }
            default: break
            }
        }
        var rules = RideRules()
        var log = RideHistory(migration: needsArchive ? stage : nil)
        let room = try payload.trace.reconstructed(
            stage: source, prior: prior, oldMask: oldMask,
            before: { log.willStep($1, state: $0, rules: rules) },
            observe: {
                rules.observe($0)
                log.didStep($0)
            })
        guard !rules.finished(room), room.seating.key == payload.seats, room.phase == payload.phase,
            Self.waveIndex(room) == payload.waveIndex, room.scenicOffset == payload.scenicOffset,
            room.hash == payload.stateHash
        else { throw Validation.input }
        if payload.trace.wasV5 {
            let live = try room.transferred(to: stage)
            let pending = room.translated(payload.pending, to: stage)
            return (live, rules, payload.trace.inputs, pending, log)
        }
        return (room, rules, payload.trace.inputs, payload.pending, log)
    }
}
