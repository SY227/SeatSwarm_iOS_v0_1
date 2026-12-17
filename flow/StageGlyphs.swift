#if SWIFT_PACKAGE
    import SeatCore
#endif

/// The folded note can show environmental and optional wishes not present
/// in the initial rider bubbles. Include these in the same upload batch.
public enum StageGlyphs {
    public static func required(for room: State) -> Set<RuleGlyph> {
        let stage = room.stage
        var glyphs = Set(stage.cast.flatMap { room.rules($0).map { RuleGlyph($0.preference) } })
        glyphs.formUnion(RuleReadout(room).lines.map(\.glyph))
        glyphs.formUnion([.near(.cat), .near(.bunny), .window, .quiet])
        glyphs.formUnion([.openView, .freshAir, .likesNoise, .bakery])
        glyphs.formUnion(stage.timeline.map { .scenery($0.scenery) })
        glyphs.insert(.scenery(.tunnel))
        if let visit = StoryVisit(stage) { glyphs.insert(RuleGlyph(visit.wish)) }
        return glyphs
    }
}
