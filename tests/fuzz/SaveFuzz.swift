import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class CorruptSaveTests: XCTestCase {
    func testDamagedSaveFallsBackToFreshProgress() throws {
        let stages = try StageCatalog.load()
        var journey = Journey(stages: stages)
        for event in [FlowEvent.skip, .journey, .play(1)] { XCTAssertTrue(journey.send(event)) }
        for stage in stages {
            XCTAssertTrue(journey.send(.complete(happyTicks: stage.duration / 2)))
            if case .transition = journey.screen { journey.send(.skip) }
        }
        let data = try journey.encoded()
        let fresh = Journey(stages: stages)
        let baseline = try fresh.encoded()
        let count = deep ? 10_000 : 512
        var rng = RNG(seed: 0xF111E)
        for end in 0..<data.count {
            let short = Journey.load(Data(data.prefix(end)), stages: stages)
            XCTAssertEqual(try short.encoded(), baseline, "Truncated at byte \(end)")
        }
        for trial in 0..<count {
            var corrupt = data
            let position = rng.next(corrupt.count)
            switch trial % 3 {
            case 0: corrupt[position] ^= UInt8(rng.next(255) + 1)
            case 1: corrupt.remove(at: position)
            default: corrupt.insert(UInt8(rng.next(256)), at: position)
            }
            let candidate = Journey.load(corrupt, stages: stages)
            guard try candidate.encoded() == baseline else {
                return XCTFail("Accepted corrupted progress at trial \(trial), byte \(position)")
            }
        }
        print("Rejected \(data.count) truncated saves and \(count) seeded save mutations")
    }
}
