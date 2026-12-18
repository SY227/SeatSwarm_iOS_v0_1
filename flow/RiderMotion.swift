#if SWIFT_PACKAGE
    import SeatCore
#endif

/// One sampled pose. Coordinates are in artwork units, scales and progress
/// in thousandths, and lean in milliradians. No input depends on this pose.
public struct RiderMotion: Equatable {
    public let progressMilli: Int
    public let xMilli: Int
    public let yMilli: Int
    public let rise: Int
    public let leanMilli: Int

    public init(
        progressMilli: Int = 0, xMilli: Int = 1000, yMilli: Int = 1000, rise: Int = 0, leanMilli: Int = 0
    ) {
        self.progressMilli = progressMilli
        self.xMilli = xMilli
        self.yMilli = yMilli
        self.rise = rise
        self.leanMilli = leanMilli
    }

    public static let still = RiderMotion()

    public static func linear(frame: Int, duration: Int) -> RiderMotion {
        guard duration > 0, duration <= Ride.maxLatencyTicks else { return RiderMotion(progressMilli: 1000) }
        return RiderMotion(progressMilli: 1000 * min(duration, max(frame, 0)) / duration)
    }
}

public extension RiderMotion {
    /// Lift follows the finger from the first sample. The press acts on
    /// the cutout alone, never on the hit region or the drag offset.
    static func lift(frame: Int) -> RiderMotion {
        guard frame >= 0 else { return .still }
        let press = Ride.liftPressMilli
        let held = 1000 + 3 * press - press / 3
        guard frame < Ride.liftFrames else { return RiderMotion(xMilli: held, yMilli: held) }
        switch frame {
        case 0: return RiderMotion(xMilli: 1000 + press, yMilli: 1000 + press / 2)
        case 1: return RiderMotion(xMilli: 1000 + 2 * press)
        default: return RiderMotion(xMilli: held, yMilli: held - press)
        }
    }

    /// Both trajectories start immediately and arrive on the commit tick.
    /// The lifted rider leads slightly and travels over the yielding rider.
    static func transfer(frame: Int, duration: Int, lead: Bool) -> RiderMotion {
        let t = linear(frame: frame, duration: duration).progressMilli
        let smooth = t * t * (3000 - 2 * t) / 1_000_000
        let arch = 4 * t * (1000 - t) / 1000
        let offset = lead ? arch : -arch
        let progress = (3 * smooth + 2 * t) / 5 + offset / 20
        let rise = (lead ? Ride.swapRise : -Ride.displacedDip) * arch / 1000
        let start = lead ? lift(frame: Ride.liftFrames).xMilli : 1000
        let size = 1000 + (start - 1000) * (1000 - progress) / 1000
        return RiderMotion(
            progressMilli: progress, xMilli: size, yMilli: size, rise: rise, leanMilli: -offset / 14)
    }

    /// The cushion takes the weight before the shoulders rebound. Preserve
    /// the resting silhouette by spreading the contact sideways.
    static func land(frame: Int, rider: Species, happy: Bool) -> RiderMotion {
        guard frame >= 0, frame < Ride.landFrames else { return .still }
        let contact = max(0, 2 - abs(frame - 1))
        let spring = max(0, 3 - abs(frame - 4))
        let x = 1000 + Ride.landPressMilli * contact / 2
        let y = 1000 + Ride.landPressMilli * spring / 3
        var rise = max(0, 4 - abs(frame - 5))
        var lean = 0
        if happy {
            let answer = max(0, 3 - abs(frame - 8))
            switch rider {
            case .dog:
                // A wag of recognition and its smaller return.
                lean = 15 * spring - 9 * answer
                rise *= 2
            case .cat, .bunny:
                // The pair tip toward each other, then sit back together.
                lean = (rider == .cat ? 1 : -1) * 11 * max(0, 5 - abs(frame - 6))
                rise *= 2
            case .duckling:
                // One high skip and a second tiny hop beside Mum.
                rise = 5 * spring + 3 * answer
                lean = -8 * spring + 8 * answer
            case .parentDuck:
                lean = 10 * answer
            case .owl, .parrot, .skunk:
                rise *= 2
            }
        }
        return RiderMotion(xMilli: x, yMilli: y, rise: rise, leanMilli: lean)
    }
}
