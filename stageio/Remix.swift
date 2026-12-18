#if SWIFT_PACKAGE
    import SeatCore
#endif

extension StageCatalog {
    /// Opt in separately from load(). A missing finale or failed proof must
    /// never substitute a campaign room or create an unchecked puzzle.
    public static func verifiedRemix(venue: Venue, stages: [StageDefinition]) -> VerifiedRemix? {
        VerifiedRemix.verified(venue: venue, stages: stages)
    }
}
