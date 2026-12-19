import Foundation

/// A confirmed request is itself a complete, checksummed v1 save. Published
/// first and removed last, it makes every remaining step safe to repeat.
struct JourneyReset {
    static let stories = "seatSwarm.stories.v1"
    static let album = "seatSwarm.album.v1"
    static let radio = "didShowJourneyRadio"

    let progress: URL
    let paused: URL
    let defaults: UserDefaults

    private var marker: URL { progress.appendingPathExtension("reset") }
    var pending: Bool { FileManager.default.fileExists(atPath: marker.path) }

    func prepare(_ fresh: Data) throws {
        try fresh.write(to: marker, options: .atomic)
    }

    func finish() throws -> Data {
        let fresh = try Data(contentsOf: marker)
        if FileManager.default.fileExists(atPath: paused.path) {
            try FileManager.default.removeItem(at: paused)
        }
        for key in [Self.stories, Self.album, Self.radio] {
            defaults.removeObject(forKey: key)
        }
        // Do not retire the marker while the changes are only in memory.
        guard defaults.synchronize() else { throw CocoaError(.fileWriteUnknown) }
        try fresh.write(to: progress, options: .atomic)
        try FileManager.default.removeItem(at: marker)
        return fresh
    }
}
