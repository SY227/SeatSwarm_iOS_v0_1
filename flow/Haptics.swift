#if SWIFT_PACKAGE
    import SeatCore
#endif

/// The app converts these integer percentages to UIKit intensities at output.
public enum HapticEvent: CaseIterable, Equatable, Sendable {
    case lift, hoverValid, land, chainRipple, frownSoft, stamp

    public var strength: Int {
        switch self {
        case .lift: return Ride.hapticLift
        case .hoverValid: return Ride.hapticHover
        case .land: return Ride.hapticLand
        case .chainRipple: return Ride.hapticRipple
        case .frownSoft: return Ride.hapticFrown
        case .stamp: return Ride.hapticStamp
        }
    }

    public static func validHover(
        from previous: SeatID?, to target: SeatID?, rider: Species, in room: State
    ) -> Bool {
        guard let target, previous != target else { return false }
        return room.canMove(rider, to: target)
    }
}

@MainActor
public protocol HapticOutput: AnyObject {
    func prepare(_ event: HapticEvent)
    func play(_ event: HapticEvent)
}

/// Touches fire immediately. Coalesce simultaneous exchanges and the ticket
/// callback into one contact in the same redraw. Nothing is scheduled later.
@MainActor
public final class HapticChoreographer {
    private let output: HapticOutput
    private var pending: HapticEvent?

    public init(output: HapticOutput) {
        self.output = output
    }

    public func prepare(_ event: HapticEvent, enabled: Bool, replay: Bool) {
        guard Ride.haptics, enabled, !replay else { return }
        output.prepare(event)
    }

    public func send(_ event: HapticEvent, enabled: Bool, replay: Bool) {
        guard Ride.haptics, enabled, !replay else { return }
        output.play(event)
    }

    public func landed(sweep: Bool, frown: Bool) {
        if sweep {
            pending = .chainRipple
        } else if pending != .chainRipple && pending != .stamp {
            if frown {
                pending = .frownSoft
            } else if pending == nil {
                pending = .land
            }
        }
    }

    public func stamped() {
        if pending != .chainRipple { pending = .stamp }
    }

    public func finishFrame(enabled: Bool, replay: @autoclosure () -> Bool) {
        guard let event = pending else { return }
        pending = nil
        send(event, enabled: enabled, replay: replay())
    }

    public func reset() {
        pending = nil
    }
}
