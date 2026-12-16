import SeatFlow
import XCTest

final class VoiceAllocatorTests: XCTestCase {
    func testINV72DuckingAndVoiceLimit() {
        var mixer = VoiceAllocator(limit: 12, decibels: -2)
        XCTAssertEqual(mixer.capacity, 3)
        XCTAssertEqual(mixer.attenuation, 0)
        XCTAssertLessThanOrEqual(VoiceAllocator.attackMilliseconds, 80)
        XCTAssertGreaterThan(VoiceAllocator.attackMilliseconds, 0)
        for name in ["owl", "dog", "duckling", "cat"] { mixer.enqueue(.rider(name)) }
        for _ in 0..<3 { XCTAssertNotNil(mixer.start()) }
        XCTAssertNil(mixer.start())
        XCTAssertEqual(mixer.active.count, 3)
        XCTAssertLessThanOrEqual(mixer.attenuation, -6)
        XCTAssertEqual(mixer.enqueue(.stamp("stamp")), "owl")
        XCTAssertEqual(mixer.start(), .stamp("stamp"))
        XCTAssertEqual(mixer.active.count, 3)
        for name in ["dog", "duckling"] { mixer.finish(name) }
        XCTAssertLessThanOrEqual(mixer.attenuation, -6)
        mixer.finish("stamp")
        XCTAssertEqual(mixer.attenuation, 0)
    }

    func testINV72BurstRetainsEveryStamp() {
        var mixer = VoiceAllocator(limit: 2, decibels: -6)
        var heard = [String]()
        let stamps = (0..<200).map { $0.isMultiple(of: 7) ? "ruleChord" : "stamp" }
        for (i, name) in stamps.enumerated() {
            mixer.enqueue(.world("cue-band"))
            mixer.enqueue(.rider("rider-\(i)"))
            mixer.enqueue(.stamp(name))
            while let cue = mixer.start() {
                if case .stamp(let key) = cue { heard.append(key) }
            }
            XCTAssertLessThanOrEqual(mixer.active.count, 2)
        }
        for _ in 0..<210 {
            let batch = mixer.active
            for cue in batch { mixer.finish(cue.name) }
            while let cue = mixer.start() {
                if case .stamp(let key) = cue { heard.append(key) }
            }
        }
        XCTAssertEqual(heard.count, stamps.count)
        XCTAssertEqual(heard.filter { $0 == "ruleChord" }.count, stamps.filter { $0 == "ruleChord" }.count)
        XCTAssertTrue(mixer.active.isEmpty)
        XCTAssertEqual(mixer.attenuation, 0)
    }

    func testINV72SwellOnlyOncePerSettle() {
        var mixer = VoiceAllocator(limit: 2, decibels: -6)
        XCTAssertFalse(mixer.settle(false))
        XCTAssertTrue(mixer.settle(true))
        XCTAssertFalse(mixer.settle(true))
        XCTAssertFalse(mixer.settle(false))
        XCTAssertTrue(mixer.settle(true))
    }
}
