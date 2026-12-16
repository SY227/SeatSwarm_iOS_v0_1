import Foundation
import SeatFlow
import StageIO
import XCTest

/// A presentation preference must survive restart without invalidating an older journey.
final class SignPreferencesTests: XCTestCase {
    func testSignChangesKeepThePriorSaveChecksumWhenRestoredToDefault() throws {
        let v3 = Data(
            #"""
            {"checksum":"c8cdeb87afd73932","progress":{"awards":{"1":2,"2":3},"preferences":{"haptics":true,"hintChoice":false,"music":false,"reduced":true,"relaxChoice":true,"sound":true},"scores":[],"started":true},"version":1}
            """#.utf8)
        let stages = try StageCatalog.load()
        var route = Journey.load(v3, validatedStages: stages)
        XCTAssertEqual(route.totalLanterns, 5)
        XCTAssertEqual(route.current, 3)
        XCTAssertEqual(route.preferences.signs, .always)
        XCTAssertEqual(try route.encoded(), v3)
        XCTAssertTrue(route.send(.skip))
        XCTAssertTrue(route.send(.settings))
        for mode in [SignMode.unhappy, .tap, .always] {
            var options = route.preferences
            options.signs = mode
            XCTAssertTrue(route.send(.change(options)))
            let restored = Journey.load(try route.encoded(), validatedStages: stages)
            XCTAssertEqual(restored.totalLanterns, 5)
            XCTAssertEqual(restored.preferences, options)
            XCTAssertTrue(restored.preferences.relax)
            XCTAssertFalse(restored.preferences.music)
            XCTAssertFalse(restored.preferences.hints)
        }
        XCTAssertEqual(try route.encoded(), v3)
    }
}
