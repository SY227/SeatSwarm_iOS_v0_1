#if SWIFT_PACKAGE
    import SeatCore
#endif

/// Presentation follows the completed simulation tick. There is no second
/// timer and the ticket cannot advance, end or interrupt a ride.
struct ArrivalFeedback {
    enum Mode { case hidden, happy, stretch, arriving, draining }
    struct Display {
        let mode: Mode
        let step: Int
        let cheer: Bool
    }

    static let steps = 120
    private var stage: UInt64?
    private var lastTick = 0
    private var happy = false
    private var step = 0

    mutating func observe(_ room: State, settled: Int) -> Display {
        if stage != room.stage.fingerprint || room.tick < lastTick {
            stage = room.stage.fingerprint
            happy = false
            step = 0
        }
        let elapsed = max(0, room.tick - lastTick)
        lastTick = room.tick
        let everyone =
            room.happy && room.swaps.isEmpty && room.buffered.isEmpty
            && (settled > 0 || RideRules.allContent(room))
        let cheer = everyone && !happy
        happy = everyone
        let mode: Mode
        if everyone && settled > 0 {
            let ticks = Ride.hz * (room.stage.isTutorial ? 4 : 5)
            step = min(Self.steps, Self.steps * settled / ticks)
            mode = .arriving
        } else if everyone {
            step = 0
            mode = room.tick < room.stage.lastWaveTick ? .stretch : .happy
        } else {
            // The actual settle resets immediately. Let its visible ink recede
            // in at most a third of a second, even after a long happy stretch.
            step = max(0, step - elapsed * 6)
            mode = step > 0 ? .draining : .hidden
        }
        return Display(mode: mode, step: step, cheer: cheer)
    }

    static func nextView(_ room: State) -> Segment? {
        guard let future = room.upcoming, future.side != room.exterior.side,
            future.at - room.tick <= Ride.hz * 2,
            room.stage.cast.contains(where: {
                room.rules($0).contains(where: { $0.preference.family == .view })
            })
        else { return nil }
        return future
    }
}
