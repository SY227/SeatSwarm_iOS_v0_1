import Foundation
#if SWIFT_PACKAGE
    import SeatCore
#endif

public enum StageCatalog {
    public static func decode(_ data: Data) throws -> StageDefinition {
        guard data.count <= 256_000, Replay.validBytes(Array(data)) else { throw StageError.malformed }
        do { return try JSONDecoder().decode(StageDefinition.self, from: data) } catch let error as StageError
        { throw error } catch { throw StageError.malformed }
    }
    public static func load() throws -> [StageDefinition] {
        #if os(iOS)
            guard let base = Bundle.main.resourceURL else { throw StageError.malformed }
        #else
            let base = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        #endif
        return try load(at: base.appendingPathComponent("content/stages"))
    }
    public static func load(at root: URL) throws -> [StageDefinition] {
        guard
            let files = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
        else { throw StageError.malformed }
        var result = [StageDefinition]()
        for case let url as URL in files where url.pathExtension == "json" {
            let stage = try decode(Data(contentsOf: url))
            guard url.deletingLastPathComponent().lastPathComponent == stage.venue.rawValue else {
                throw StageError.identity
            }
            result.append(stage)
        }
        result.sort { $0.id < $1.id }
        guard !result.isEmpty, result.enumerated().allSatisfy({ $0.element.id == $0.offset + 1 }) else {
            throw StageError.identity
        }
        return result
    }
}
