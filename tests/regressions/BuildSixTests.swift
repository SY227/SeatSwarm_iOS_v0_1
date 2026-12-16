import SeatFlow
import StageIO
import XCTest

final class BuildSixTests: XCTestCase {
    func testAllFeaturesOptOutSeparately() {
        let switches: [(String, KeyPath<ExperienceFlags, Bool>)] = [
            ("DailySeat", \.dailySeat), ("Album", \.album), ("Chains", \.chains),
            ("Surprises", \.surprises), ("Story", \.story), ("Juice", \.juice),
            ("Completion", \.completion), ("Lessons", \.lessons),
        ]
        for (name, key) in switches {
            XCTAssertTrue(ExperienceFlags(arguments: [])[keyPath: key])
            let flags = ExperienceFlags(arguments: ["-no" + name])
            for (other, field) in switches {
                XCTAssertEqual(flags[keyPath: field], other != name)
            }
        }
    }

    func testConfirmationIsOneShotAndDefaultsToKeep() {
        var choice = DiscardConfirmation()
        XCTAssertFalse(choice.confirm())
        choice.ask()
        XCTAssertTrue(choice.pending)
        choice.keep()
        XCTAssertFalse(choice.confirm())
        choice.ask()
        XCTAssertTrue(choice.confirm())
        XCTAssertFalse(choice.confirm())
        XCTAssertFalse(choice.pending)
    }
}
