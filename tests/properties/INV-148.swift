import SeatCore
import SeatFlow
import StageIO
import XCTest

final class ReachTests: XCTestCase {
    func testINV148EveryReachHasShapeAndWords() throws {
        let direct = NeighbourKind.allCases.map(Reach.neighbour)
        let reaches = direct + [.earshot]
        XCTAssertEqual(Set(reaches.map(\.phrase)).count, reaches.count)
        XCTAssertEqual(Set(reaches.map(\.spoken)).count, reaches.count)
        XCTAssertEqual(reaches.filter(\.dashed), [.earshot])
        for reach in reaches {
            XCTAssertFalse(reach.phrase.isEmpty)
            XCTAssertFalse(reach.spoken.isEmpty)
        }
        for stage in try StageCatalog.load() {
            let directions = Adjacency.directions(in: stage.graph)
            switch stage.venue {
            case .bus, .ferry: XCTAssertEqual(directions, "same bench")
            case .cafe: XCTAssertEqual(directions, "bench or across the table")
            case .wedding:
                XCTAssertTrue(directions.contains("behind"))
                XCTAssertTrue(directions.contains("ahead"))
                XCTAssertTrue(directions.contains("across"))
            case .theater, .concert: XCTAssertEqual(directions, "same row")
            }
            let room = State(stage: stage)
            for who in stage.cast {
                let readout = RuleReadout(room, selected: who)
                for line in readout.lines where line.need {
                    XCTAssertLessThanOrEqual(line.displayText.split(separator: " ").count, 8)
                    XCTAssertTrue(readout.spoken.contains(line.displayText))
                    switch line.glyph {
                    case .company, .alone, .near, .avoid, .nearGroup, .freshAir:
                        XCTAssertTrue(line.displayText.contains(directions))
                    case .quiet:
                        XCTAssertTrue(line.displayText.hasPrefix("Wants quiet (no chatter within two seats)"))
                        XCTAssertFalse(line.displayText.contains("dashed"))
                    case .bakery, .window, .sightline, .openView, .scenery, .likesNoise, .sheltered,
                        .faceTravel:
                        break
                    }
                }
            }
        }
    }
}
