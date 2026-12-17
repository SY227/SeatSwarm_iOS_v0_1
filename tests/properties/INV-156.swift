import Foundation
import SeatCore
import StageIO
import XCTest

final class CampaignParTests: XCTestCase {
    /// Play the solver's existing timed commands from the authored start. A par
    /// must count actual committed drops, including the last change of scenery.
    func testINV156SolverReachesPar() throws {
        let rooms = try StageCatalog.load()
        XCTAssertEqual(rooms.map(\.id), Array(1...48))
        var landed = 0
        for stage in rooms {
            let path = String(format: "replays/golden/stages/%02d.json", stage.id)
            let data = try Data(contentsOf: StageFixtures.root.appendingPathComponent(path))
            let replay = try JSONDecoder().decode(Replay.self, from: data)
            let par = stage.lanterns.moves
            XCTAssertEqual(replay.inputs.count, par, path)
            XCTAssertEqual(replay.ticks, stage.duration, path)
            var atPar = false
            let result = try replay.reconstructed(stage: stage) { room in
                if room.tick >= stage.lastWaveTick && room.happy && room.metrics.committed == par {
                    atPar = true
                }
            }
            XCTAssertTrue(atPar, path)
            XCTAssertEqual(result.metrics.committed, par, path)
            landed += result.metrics.committed
        }
        print("INV-156 solver replays reached par in \(rooms.count) rooms with \(landed) drops.")
    }
}
