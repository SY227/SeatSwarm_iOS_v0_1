#if targetEnvironment(simulator)
    extension RideController {
        /// Reproduce a family solving The Orchard Road in 20 s, then waiting
        /// the normal 5 s to finish. Route and awards remain isolated.
        func qaLanternVariant() -> String {
            precondition(stages.count == 48)
            let room = stages[1]
            var trial = Journey(validatedStages: [room])
            precondition(trial.send(.skip))
            trial.recordFirstHappy(20 * Ride.hz)
            let won = trial.send(.finish(happyTicks: 5 * Ride.hz, elapsed: 25 * Ride.hz, swaps: 3))
            precondition(won)
            #if SW_G_A
                let label = "A"
                precondition(room.duration == 90 * Ride.hz && trial.lastAward == 1)
            #elseif SW_G_B
                let label = "B"
                precondition(trial.lastAward == 3)
            #else
                let label = "C"
                precondition(trial.lastAward >= 2 && room.duration == 60 * Ride.hz)
            #endif
            return
                "S-G \(label) first happy 20s, cap \(room.duration / Ride.hz)s, lanterns \(trial.lastAward)"
        }
    }
#endif
