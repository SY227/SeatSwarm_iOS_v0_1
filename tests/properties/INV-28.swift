import Foundation
import SeatCore
import SeatFlow
import StageIO
import XCTest

final class SaveTests: XCTestCase {
    private func assertFresh(_ input: Data?, stages: [StageDefinition], _ label: String) {
        let result = Journey.load(input, stages: stages)
        XCTAssertEqual(result.screen, .opening, label)
        XCTAssertEqual(result.completed, 0, label)
        XCTAssertEqual(result.current, 1, label)
        XCTAssertFalse(result.hasSave, label)
        XCTAssertEqual(result.preferences, Preferences(), label)
    }

    func testSaveIntegrity() throws {
        let stages = try StageCatalog.load()
        var options = Preferences()
        options.sound = false
        options.music = false
        options.haptics = false
        options.reduced = true
        var original = Journey(stages: stages)
        XCTAssertTrue(original.send(.skip))
        XCTAssertTrue(original.send(.settings))
        XCTAssertTrue(original.send(.change(options)))
        let settings = Journey.load(try original.encoded(), stages: stages)
        XCTAssertEqual(settings.preferences, options)
        XCTAssertFalse(settings.hasSave)
        XCTAssertTrue(original.send(.back))
        XCTAssertTrue(original.send(.journey))
        XCTAssertTrue(original.send(.play(1)))
        XCTAssertTrue(original.send(.complete(happyTicks: 71)))
        let data = try original.encoded()
        var restored = Journey.load(data, stages: stages)
        XCTAssertEqual(restored.screen, .opening)
        XCTAssertEqual(restored.current, 2)
        XCTAssertEqual(restored.completed, 1)
        XCTAssertEqual(restored.preferences, options)
        XCTAssertEqual(try restored.encoded(), data)
        XCTAssertTrue(restored.send(.skip))
        XCTAssertTrue(restored.send(.resume))
        XCTAssertEqual(restored.screen, .stage(2))

        // A valid, canonical save with only the version changed must still fail.
        let exact = try XCTUnwrap(String(data: data, encoding: .utf8))
        let future = exact.replacingOccurrences(of: "\"version\":1", with: "\"version\":2")
        XCTAssertNotEqual(exact, future)
        assertFresh(Data(future.utf8), stages: stages, "future version")
        let damaged = exact.replacingOccurrences(of: "[71]", with: "[72]")
        XCTAssertNotEqual(exact, damaged)
        assertFresh(Data(damaged.utf8), stages: stages, "checksum")
        assertFresh(nil, stages: stages, "missing file")
        assertFresh(Data(repeating: 32, count: 65_537), stages: stages, "oversized file")
    }

    func testRejectInvalidProgressEvenWithValidChecksum() throws {
        let stages = try StageCatalog.load()
        func snapshot(_ ticks: [Int], started: Bool) throws -> Data {
            let progress: [String: Any] = [
                "scores": ticks, "started": started,
                "preferences": ["haptics": true, "music": true, "reduced": false, "sound": true],
            ]
            let bytes = try StageFixtures.bytes(progress)
            let hash = bytes.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
            return try StageFixtures.bytes([
                "version": 1, "progress": progress, "checksum": String(hash, radix: 16),
            ])
        }
        let valid = try snapshot([71], started: true)
        XCTAssertEqual(Journey.load(valid, stages: stages).completed, 1)
        for ticks in [
            [-1], [Int.max], [stages[0].duration + 1], Array(repeating: 0, count: stages.count + 1),
        ] {
            assertFresh(try snapshot(ticks, started: true), stages: stages, "invalid result")
        }
        assertFresh(try snapshot([71], started: false), stages: stages, "scores without a journey")
    }

    func testSaveAtEachStageBoundary() throws {
        let stages = try StageCatalog.load()
        var route = Journey(stages: stages)
        for event in [FlowEvent.skip, .journey, .play(1)] { XCTAssertTrue(route.send(event)) }
        for stage in stages {
            var checkpoint = Journey.load(try route.encoded(), stages: stages)
            XCTAssertEqual(checkpoint.current, stage.id)
            XCTAssertTrue(checkpoint.send(.elapsed))
            XCTAssertTrue(checkpoint.send(.resume))
            XCTAssertEqual(checkpoint.screen, .stage(stage.id))
            XCTAssertTrue(route.send(.complete(happyTicks: stage.duration)))
            if case .transition = route.screen { route.send(.elapsed) }
        }
        var finished = Journey.load(try route.encoded(), stages: stages)
        XCTAssertEqual(finished.completed, stages.count)
        XCTAssertEqual(finished.current, stages.count)
        for event in [FlowEvent.skip, .resume, .complete(happyTicks: 0)] {
            XCTAssertTrue(finished.send(event))
        }
        XCTAssertEqual(finished.screen, .ending(.lanternNight))
    }
}
