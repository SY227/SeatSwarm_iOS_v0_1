import SeatCore
@testable import SeatFlow
import StageIO
import XCTest

final class GuidedRideTests: XCTestCase {
    func testINV212LovelyAppearsOnlyForTheCommittedSolution() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 1 })
        var room = State(stage: stage, commitGuard: false)
        let owl = try XCTUnwrap(room.seating.seat(of: .owl))
        let landed = "Everyone has a neighbour. Lovely!"
        XCTAssertNotEqual(RuleReadout(room, selected: .duckling, target: owl).cue, landed)
        room.advance([.drop(.duckling, owl)])
        XCTAssertNotEqual(RuleReadout(room).cue, landed)
        room.waitTicks(room.tuning.animTicks)
        XCTAssertTrue(room.happy)
        XCTAssertEqual(RuleReadout(room).cue, landed)
        XCTAssertEqual(RuleReadout(room, selected: .duckling).cue, landed)
        XCTAssertNil(RuleReadout(room).instruction)
    }
}

extension GuidedRideTests {
    func testINV212GuideTracksRealSeatsAndOnlyStopOne() throws {
        var guide = GuidedRide()
        for stage in try StageCatalog.load() {
            let room = State(stage: stage, commitGuard: false)
            let before = room.hash
            guide.observe(room, entering: true)
            XCTAssertEqual(guide.step, stage.id == 1 ? .entry : .off)
            guide.observe(room)
            if stage.id == 1 {
                XCTAssertEqual(guide.step, .guide)
                XCTAssertEqual(guide.firstVisibleTick, 0)
                XCTAssertEqual(guide.source, SeatID(2))
                XCTAssertEqual(guide.target, room.seating.seat(of: .owl))
                XCTAssertEqual(guide.mum, SeatID(1))
                XCTAssertNotNil(guide.announcement)
                guide.observe(room, lifted: .duckling, over: SeatID(3))
                XCTAssertEqual(guide.step, .dragging)
                XCTAssertFalse(guide.hovering)
                guide.observe(room, lifted: .duckling, over: SeatID(0))
                XCTAssertTrue(guide.hovering)
                XCTAssertTrue(guide.visible)
                XCTAssertEqual(guide.announcement, "Drop Duckling beside Mum.")
            } else {
                XCTAssertFalse(guide.visible)
                XCTAssertNil(guide.announcement)
            }
            guide.observe(room, enabled: false)
            XCTAssertEqual(guide.step, .off)
            XCTAssertNil(guide.target)
            XCTAssertEqual(room.hash, before)
        }
    }

    func testINV212CancelWrongMoveUndoAndArrival() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 1 })
        let start = State(stage: stage, commitGuard: false)
        var guide = GuidedRide()
        var room = start
        guide.observe(room, lifted: .duckling)
        guide.observe(room)
        XCTAssertEqual(guide.step, .retry)
        room.waitTicks(89)
        guide.observe(room)
        XCTAssertFalse(guide.visible)
        room.advance()
        guide.observe(room)
        XCTAssertEqual(guide.step, .guide)
        room.advance([.drop(.parentDuck, SeatID(5))])
        room.waitTicks(room.tuning.animTicks)
        XCTAssertEqual(room.metrics.committed, 1)
        guide.observe(room)
        XCTAssertEqual(guide.step, .retry)
        room.waitTicks(90)
        guide.observe(room)
        XCTAssertEqual(guide.target, SeatID(4))
        guide.observe(start)
        XCTAssertEqual(guide.target, SeatID(0))
        room = start
        room.advance([.drop(.duckling, SeatID(0))])
        guide.observe(room)
        XCTAssertNotEqual(guide.step, .landed)
        room.waitTicks(room.tuning.animTicks)
        guide.observe(room)
        XCTAssertEqual(guide.step, .landed)
        XCTAssertFalse(guide.visible)
        XCTAssertEqual(guide.announcement, RuleReadout(room).cue)
        guide.observe(start)
        XCTAssertEqual(guide.step, .guide)
    }
}
