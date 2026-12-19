#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Compare semantic inputs before crossing into UIKit. A tick by itself is
/// never an invalidation. Story and album observers still see every reading.
struct ReadingChanges {
    struct Edits: OptionSet {
        let rawValue: Int
        static let tools = Edits(rawValue: 1)
        static let note = Edits(rawValue: 2)
        static let ticket = Edits(rawValue: 4)
        static let clock = Edits(rawValue: 8)
        static let stamps = Edits(rawValue: 16)
    }

    private var stage: UInt64?
    private var seating: Seating?
    private var reading: RuleReadout?
    private var moves = 0
    private var held = false
    private var reduced = false
    private var hints = false
    private var undo = false
    private var clock: RushClock?
    private var mastery: Set<MasteryStamp> = []

    mutating func consume(
        _ next: RuleReadout, in room: State, reduced: Bool, dragging: Bool,
        hints: Bool, canUndo: Bool, needsPeekRefresh: Bool, clock: RushClock?,
        mastery: Set<MasteryStamp>
    ) -> Edits {
        var edits: Edits = []
        let entered = stage != room.stage.fingerprint
        let count = max(0, room.metrics.committed - room.metrics.undos)
        if entered || self.hints != hints || undo != canUndo {
            edits.insert(.tools)
            self.hints = hints
            undo = canUndo
        }
        if entered || needsPeekRefresh || edits.contains(.tools) || held != dragging
            || self.reduced != reduced || seating != room.seating || reading != next
        {
            edits.insert(.note)
            held = dragging
            seating = room.seating
            self.reduced = reduced
        }
        if entered || moves != count || reading?.happy != next.happy || reading?.pips != next.pips
            || reading?.preview != next.preview
        {
            edits.insert(.ticket)
            moves = count
        }
        if entered || self.clock != clock {
            edits.insert(.clock)
            self.clock = clock
        }
        if entered || self.mastery != mastery {
            edits.insert(.stamps)
            self.mastery = mastery
        }
        if edits.contains(.note) { reading = next }
        stage = room.stage.fingerprint
        return edits
    }
}
