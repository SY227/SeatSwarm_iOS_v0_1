import Foundation
import SeatCore
import StageIO
import XCTest

final class StageIsolationTests: XCTestCase {
    func testUTF8StageProseKeepsStrictReplayWireFormat() throws {
        var raw = try StageFixtures.object(Data(contentsOf: XCTUnwrap(StageFixtures.files.first)))
        raw["title"] = "Sparrow’s Café"
        raw["storyBeat"] = "窗邊的小鴨"
        let bytes = try StageFixtures.bytes(raw)
        let stage = try StageCatalog.decode(bytes)
        XCTAssertEqual(stage.title, "Sparrow’s Café")
        XCTAssertEqual(stage.storyBeat, "窗邊的小鴨")
        XCTAssertFalse(Replay.validBytes(Array(bytes)))
    }

    func testINV36PoisonedStageLeavesOtherIDsIntact() throws {
        let fs = FileManager.default
        let root = fs.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let source = URL(fileURLWithPath: "content/stages")
        try fs.copyItem(at: source, to: root)
        defer { try? fs.removeItem(at: root) }
        let poisoned = root.appendingPathComponent("theater/17.json")
        try Data([0x7B, 0xFF]).write(to: poisoned)
        var reports = [String]()
        let stages = try StageCatalog.load(at: root) { url, _ in reports.append(url.lastPathComponent) }
        XCTAssertEqual(reports, ["17.json"])
        XCTAssertEqual(stages.map(\.id), (1...48).filter { $0 != 17 })
        for stage in stages {
            XCTAssertTrue(State(stage: stage).violations().isEmpty)
        }
    }
}
