/// Monotonic listener time, independent of the simulation rate. Keep the gate
/// across stops so a stage change or undo cannot immediately repeat a call.
struct CallRotation {
    enum Mood: Int, CaseIterable { case upset, uneasy, content, delighted }

    private var indices: [String: [Int]] = [:]
    private var after: [String: Double] = [:]
    private var roomAfter: Double = 0

    mutating func take(_ name: String, mood: Mood, now: Double) -> Int? {
        guard now >= roomAfter, now >= (after[name] ?? 0) else { return nil }
        var cursors = indices[name] ?? Array(repeating: 0, count: Mood.allCases.count)
        let variant = cursors[mood.rawValue]
        cursors[mood.rawValue] = (variant + 1) % 4
        indices[name] = cursors
        after[name] = now + 20
        roomAfter = now + 8
        return mood.rawValue * 4 + variant
    }
}
