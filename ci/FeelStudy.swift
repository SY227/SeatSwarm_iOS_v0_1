// Standalone portable probe. Each invocation links a single candidate and
// the same production simulation. No fixture is part of a shipping target.
import Foundation

@MainActor
private final class PulseProbe: HapticOutput {
    var pulses = [HapticEvent]()

    func prepare(_ event: HapticEvent) {}
    func play(_ event: HapticEvent) { pulses.append(event) }
}

@main
enum FeelStudy {
    private static func sample(_ label: String, _ frame: Int, _ pose: RiderMotion) {
        print("POSE", label, frame, pose.progressMilli, pose.xMilli, pose.yMilli, pose.rise, pose.leanMilli)
    }

    @MainActor
    static func main() throws {
        let probe = PulseProbe()
        let haptics = HapticChoreographer(output: probe)
        for event in HapticEvent.allCases {
            haptics.send(event, enabled: true, replay: false)
        }
        print("PULSES", probe.pulses.map { String(describing: $0) }.joined(separator: ","))
        for frame in 0...Ride.liftFrames {
            sample("lift", frame, .lift(frame: frame))
        }
        for frame in 0...Ride.animTicks {
            for lead in [true, false] {
                let pose = RiderMotion.transfer(frame: frame, duration: Ride.animTicks, lead: lead)
                sample(lead ? "lead" : "other", frame, pose)
            }
        }
        for rider in Species.allCases {
            for frame in 0...Ride.landFrames {
                for happy in [true, false] {
                    let pose = RiderMotion.land(frame: frame, rider: rider, happy: happy)
                    sample((happy ? "happy" : "frown") + String(rider.rawValue), frame, pose)
                }
            }
        }
        let stages = try StageCatalog.load()
        precondition(stages.count == 48)
        for index in [1, 9, 25, 41] {
            let stage = stages[index - 1]
            precondition(stage.id == index)
            var digest: UInt64 = 14695981039346656037
            var count = 0
            for rider in stage.cast {
                for target in stage.graph.ids {
                    var room = State(stage: stage, seed: 227, commitGuard: false)
                    guard room.canMove(rider, to: target) else { continue }
                    let tick = room.tick + 1
                    room.advance([.drop(rider, target)])
                    precondition(room.swaps.count == 1 && room.swaps.first?.released == tick)
                    for frame in 0..<Ride.animTicks {
                        precondition(room.tick == tick + frame && room.lastCommits.isEmpty)
                        for lead in [true, false] {
                            let pose = RiderMotion.transfer(frame: frame, duration: Ride.animTicks, lead: lead)
                            precondition((0...1000).contains(pose.progressMilli))
                        }
                        digest = (digest ^ room.hash) &* 1099511628211
                        room.advance()
                    }
                    precondition(room.tick == tick + Ride.animTicks && room.lastCommits.count == 1)
                    precondition(room.seating.occupant(target) == rider && room.violations().isEmpty)
                    digest = (digest ^ room.hash) &* 1099511628211
                    count += 1
                }
            }
            precondition(count == stage.cast.count * (stage.graph.count - 1))
            print("TRACE", index, count, Ride.animTicks, digest)
        }
    }
}
