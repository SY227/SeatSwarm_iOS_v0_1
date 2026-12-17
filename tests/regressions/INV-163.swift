#if AUDIO_POLICY_TESTS
    import Foundation

    /// Exercise the shipping queue and cutoff without an AVAudioSession.
    @main
    enum AudioPolicyTests {
        static func main() {
            let latest = LatestSnapshot<Int>()
            let first = latest.offer(1)!
            for value in 2...20000 { precondition(latest.offer(value) == nil) }
            precondition(latest.take(first) == 20000)
            precondition(latest.take(first) == nil)
            let old = latest.offer(2)!
            latest.clear()
            let fresh = latest.offer(3)!
            precondition(latest.take(old) == nil)
            precondition(latest.take(fresh) == 3)

            let work = DispatchGroup()
            let concurrent = DispatchQueue(label: "snapshots", attributes: .concurrent)
            let consumer = DispatchQueue(label: "audio")
            let slot = LatestSnapshot<Int>()
            for value in 1...10000 {
                concurrent.async(group: work) {
                    if let token = slot.offer(value) {
                        consumer.async(group: work) { precondition(slot.take(token) != nil) }
                    }
                }
            }
            precondition(work.wait(timeout: .now() + 10) == .success)
            precondition(slot.take(slot.offer(-1)!) == -1)
            precondition(!CueDeadline.stale("land", requestedAt: 0, now: 0.150))
            precondition(CueDeadline.stale("land", requestedAt: 0, now: 0.150001))
            precondition(CueDeadline.stale("stamp", requestedAt: 1, now: 2))
            precondition(!CueDeadline.stale("happy", requestedAt: 1, now: 2))
            print("INV-163 policy verified for replacement, scene changes, concurrency and stale cues.")
        }
    }
#endif
