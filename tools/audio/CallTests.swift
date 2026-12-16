/// INV-40. This standalone check also runs on Linux without AVFoundation.
@main
enum CallTests {
    static func main() {
        var calls = CallRotation()
        precondition(calls.take("owl", mood: .upset, now: 0) == 0)
        precondition(calls.take("cat", mood: .delighted, now: 7.999) == nil)
        precondition(calls.take("cat", mood: .delighted, now: 8) == 12)
        precondition(calls.take("owl", mood: .uneasy, now: 19.999) == nil)
        precondition(calls.take("owl", mood: .uneasy, now: 20) == 4)
        precondition(calls.take("owl", mood: .upset, now: 40) == 1)
        var now = 60.0
        for mood in CallRotation.Mood.allCases {
            for index in 0..<8 {
                let expected = mood.rawValue * 4 + index % 4
                precondition(calls.take("dog", mood: mood, now: now) == expected)
                precondition(calls.take("dog", mood: mood, now: now + 19.999) == nil)
                now += 20
            }
        }
        print("INV-40 passed room and rider cooldowns and all four rotations.")
    }
}
