/// A sweep affects the wave clock only. Keep the receipt outside State so
/// that archived campaigns still hash and score their original exchanges.
public enum RippleBonus: Equatable, Sendable {
    case calming

    public var graceTicks: Int { Ride.rippleGraceTicks }
}

/// Raw names are permanent keys in the local album. Declaration order is
/// also the print order on a ticket, independent of Set enumeration order.
public enum MasteryStamp: String, Codable, Hashable, CaseIterable, Sendable {
    case par, ripple, remix
}
