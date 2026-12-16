import Foundation
import SeatCore
import StageIO
import XCTest

/// Static source and coverage checks run on Linux and Mac. Tour.swift separately
/// examines the live UIKit and SpriteKit hierarchy in each Simulator configuration.
final class DiegeticVenueTests: XCTestCase {
    func testAllVenuesKeepStoryTextAndMetersOutsidePlay() throws {
        let root = StageFixtures.root
        let stages = try StageCatalog.load()
        XCTAssertEqual(Set(stages.map(\.venue)), Set(Venue.allCases))
        let gameplay = root.appendingPathComponent("app/Render/Gameplay")
        let files = try XCTUnwrap(
            FileManager.default.enumerator(at: gameplay, includingPropertiesForKeys: nil))
        let forbidden =
            #"\b(SKLabelNode|UILabel|UITextField|UITextView|CATextLayer|UIProgressView|UISlider|ProgressView|Gauge|Text|TextField|Label|storyBeat|CTLineDraw|CTFrameDraw)\b|\.shows(FPS|NodeCount|DrawCount)\s*=\s*true\b"#
        func hasHUD(_ source: String) -> Bool {
            source.range(of: forbidden, options: .regularExpression) != nil
        }
        for sample in [
            "SKLabelNode(text: score)", "scene.showsFPS = true", "UIProgressView()", "stage.storyBeat",
        ] {
            XCTAssertTrue(hasHUD(sample), sample)
        }
        var count = 0
        for case let url as URL in files where url.pathExtension == "swift" {
            let source = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(hasHUD(source), "Text or meter API in " + url.lastPathComponent)
            count += 1
        }
        XCTAssertGreaterThan(count, 0)
        let script = try String(contentsOf: root.appendingPathComponent("ci/mac-qa.sh"), encoding: .utf8)
        let captures = try XCTUnwrap(script.split(separator: "\n").first { $0.hasPrefix("screens=(") })
        let names = captures.dropFirst("screens=(".count).dropLast().split(separator: " ").map(String.init)
        let venues = Venue.allCases.map(\.rawValue)
        XCTAssertEqual(names.filter { venues.contains($0) }, venues)
        let tour = try String(
            contentsOf: root.appendingPathComponent("app/Debug/Tour.swift"), encoding: .utf8)
        for venue in venues { XCTAssertTrue(tour.contains("." + venue), "No live QA step for " + venue) }
        XCTAssertTrue(tour.contains("game.hasNoOverlay()"))
        XCTAssertTrue(tour.contains("noHUD(in: canvas)"))
        print("INV-30 inspected \(count) gameplay sources and \(venues.count) venue capture bindings")
    }
}
