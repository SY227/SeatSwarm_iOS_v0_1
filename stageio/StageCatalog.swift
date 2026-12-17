import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

public enum StageCatalog {
    /// Replay files retain their ASCII-only format. Stage prose can use UTF-8
    /// and JSON escapes, but malformed keys must never reach JSONDecoder.
    private static func validText(_ data: Data) -> Bool {
        guard data.count <= 256_000, String(data: data, encoding: .utf8) != nil else { return false }
        var depth = 0, quoted = false, escaped = false, plain = true
        for byte in data {
            if quoted {
                if byte < 32 { return false }
                if escaped { escaped = false; continue }
                if byte == 92 { escaped = true; plain = false }
                if byte >= 127 { plain = false }
                if byte == 34 { quoted = false }
                continue
            }
            switch byte {
            case 34:
                quoted = true
                plain = true
            case 58:
                if !plain { return false }
            case 123, 91: depth += 1
            case 125, 93: depth -= 1
            case 9, 10, 13, 32...126: break
            default: return false
            }
            if depth < 0 || depth > 20 { return false }
        }
        return depth == 0 && !quoted
    }

    public static func decode(_ data: Data) throws -> StageDefinition {
        guard validText(data) else { throw StageError.malformed }
        let decoder = JSONDecoder()
        if let gate = FrozenLanterns.gate(for: data), let key = LanternGate.frozenKey {
            decoder.userInfo[key] = gate
        }
        do {
            return try decoder.decode(StageDefinition.self, from: data)
        } catch let error as StageError {
            throw error
        } catch {
            throw StageError.malformed
        }
    }

    public static func load() throws -> [StageDefinition] {
        #if os(iOS)
            guard let base = Bundle.main.resourceURL else { throw StageError.malformed }
        #else
            let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        #endif
        return try load(at: base.appendingPathComponent("content/stages"))
    }

    /// IDs are permanent save and replay keys. A bad file leaves a gap.
    /// Sort before decoding for deterministic duplicate handling.
    public static func load(
        at root: URL,
        report: (URL, Error) -> Void = { print("Skipping stage", $0.lastPathComponent, $1) }
    ) throws -> [StageDefinition] {
        guard
            let files = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        else { throw StageError.malformed }
        let urls = files.compactMap { $0 as? URL }.filter { $0.pathExtension == "json" }
        var result = [Int: StageDefinition]()
        var origins = [Int: URL]()
        for url in urls.sorted(by: { $0.path < $1.path }) {
            do {
                let stage = try decode(Data(contentsOf: url))
                let name = url.deletingPathExtension().lastPathComponent
                guard url.deletingLastPathComponent().lastPathComponent == stage.venue.rawValue,
                    Int(name) == stage.id
                else { throw StageError.identity }
                guard result[stage.id] == nil else { throw StageError.duplicate }
                result[stage.id] = stage
                origins[stage.id] = url
            } catch {
                report(url, error)
            }
        }
        guard !result.isEmpty else { throw StageError.identity }
        var campaign = [StageDefinition]()
        for stage in result.values.sorted(by: { $0.id < $1.id }) {
            do {
                try StageCurve.validate(stage, after: campaign.last)
                campaign.append(stage)
            } catch {
                report(origins[stage.id] ?? root, error)
            }
        }
        return campaign
    }
}

/// Replay and one-time snapshot migration only. The campaign loader never
/// enumerates the archive or treats a historical graph as a current stop.
extension StageCatalog {
    public static func archiveV5(at file: URL) throws -> [Int: (stage: StageDefinition, mask: [Int])] {
        let data = try Data(contentsOf: file)
        guard validText(data),
            let source = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let rooms = source["rooms"] as? [String: [String: Any]],
            let graphs = source["graphs"] as? [String: [String: Any]],
            let key = CodingUserInfoKey(rawValue: "archivedSeatMask")
        else { throw StageError.malformed }
        var result = [Int: (StageDefinition, [Int])]()
        for (id, raw) in rooms {
            guard let number = Int(id), let venue = raw["venue"] as? String,
                let graph = graphs[venue]
            else { throw StageError.identity }
            var row = raw
            row["graph"] = graph
            let mask = row.removeValue(forKey: "historyMask") as? [Int] ?? []
            let decoder = JSONDecoder()
            decoder.userInfo[key] = mask
            let stage = try decoder.decode(
                StageDefinition.self, from: JSONSerialization.data(withJSONObject: row))
            guard stage.id == number else { throw StageError.identity }
            result[number] = (stage, mask)
        }
        return result
    }
}
