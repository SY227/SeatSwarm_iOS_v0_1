import Foundation
import XCTest

@testable import SeatCore

final class ReplayTests: XCTestCase {
    func testReplayMatchesLiveEveryTick() throws {
        for flag in flags {
            let seed: UInt64 = flag ? 227 : .max
            var live = State(seed: seed, commitGuard: flag)
            var driver = TouchStream(seed: seed)
            var commands: [Command] = []
            var expected: [UInt64] = []
            for _ in 0..<State.duration {
                let events = driver.events(for: live)
                commands += events.map { Command(tick: live.tick + 1, event: $0) }
                live.advance(events)
                expected.append(live.hash)
            }
            let replay = Replay(
                seed: seed, tuning: live.tuning, commitGuard: flag,
                inputs: commands, ticks: live.tick)
            let bytes = try JSONEncoder().encode(replay)
            let decoded = try JSONDecoder().decode(Replay.self, from: bytes)
            try decoded.validate()
            XCTAssertEqual(decoded.inputs, commands)
            for _ in 1...2 {
                let hashes = decoded.hashes()
                XCTAssertEqual(hashes.count, expected.count)
                if let divergence = zip(expected, hashes).enumerated().first(where: {
                    $0.element.0 != $0.element.1
                }) {
                    XCTFail("Seed \(seed), tick \(divergence.offset + 1) first divergent hash")
                    return
                }
            }
        }
    }
}
