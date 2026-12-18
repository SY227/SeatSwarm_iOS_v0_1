#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Each earned beat is both a stamp and the receipt for a travelling object.
/// Never store a second collection that could get ahead of the stamp ledger.
public enum Keepsake: String, CaseIterable, Hashable, Sendable {
    case collarLantern, sharedRibbon, paperBoat

    public var arc: Arc {
        switch self {
        case .collarLantern: return .regular
        case .sharedRibbon: return .pair
        case .paperBoat: return .firstTrip
        }
    }

    public var name: String {
        switch self {
        case .collarLantern: return "Dog’s lantern tag"
        case .sharedRibbon: return "Bunny and Cat’s ribbon"
        case .paperBoat: return "Duckling’s paper boat"
        }
    }

    /// Each line stands alone when the player finds a later stamp first.
    public func postcard(in venue: Venue) -> String {
        switch (self, venue) {
        case (.collarLantern, .bus): return "The driver clips a tiny lantern to Dog’s collar."
        case (.collarLantern, .cafe): return "Dog’s tag taps the glass. The baker waves."
        case (.collarLantern, .theater): return "Dog covers his glowing tag until the credits roll."
        case (.collarLantern, .wedding): return "Dog lights the aisle with his little lantern."
        case (.collarLantern, .ferry): return "Dog’s lantern blinks back at the lighthouse."
        case (.collarLantern, .concert): return "Dog lifts his tag. The whole town lights up."
        case (.sharedRibbon, .bus): return "Cat catches Bunny’s ribbon across the aisle."
        case (.sharedRibbon, .cafe): return "Bunny ties the ribbon round two biscuits."
        case (.sharedRibbon, .theater): return "A ribbon holds their shared blanket together."
        case (.sharedRibbon, .wedding): return "Bunny and Cat tie their ribbons into one bow."
        case (.sharedRibbon, .ferry): return "Their wedding ribbon streams behind the ferry."
        case (.sharedRibbon, .concert): return "Bunny leads. Cat twirls. Their ribbon draws a heart."
        case (.paperBoat, .bus): return "Mum folds Duckling’s first ticket into a boat."
        case (.paperBoat, .cafe): return "Duckling loads the little boat with crumbs."
        case (.paperBoat, .theater): return "Duckling steers the boat past the scary part."
        case (.paperBoat, .wedding): return "Duckling delivers a boatful of petals."
        case (.paperBoat, .ferry): return "Duckling shows the captain how to fold a boat."
        case (.paperBoat, .concert): return "Duckling folds a boat for Mum. Two captains now."
        }
    }
}

extension StoryBook {
    /// Old saves hold an unordered set. Draw one object per arc in a stable
    /// order, even after revisiting a venue or loading a partial collection.
    public var keepsakes: [Keepsake] {
        Keepsake.allCases.filter { item in stamps.contains { $0.arc == item.arc } }
    }

    public func keepsakes(in venue: Venue) -> [Keepsake] {
        Keepsake.allCases.filter { stamps.contains(ArcBeat(venue, $0.arc)) }
    }
}
