import SeatCore
@testable import SeatFlow
import StageIO
import XCTest

final class ArrivalFeedbackTests: XCTestCase {
    func testOneCheerAndFourSecondTutorialWithVisibleDrain() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 1 })
        var room = State(stage: stage, commitGuard: false)
        var rules = RideRules()
        var feedback = ArrivalFeedback()
        func step(_ input: [InputEvent] = []) -> ArrivalFeedback.Display {
            room.advance(input)
            rules.observe(room)
            return feedback.observe(room, settled: rules.settledTicks)
        }
        XCTAssertEqual(step().mode, .hidden)
        let target = try XCTUnwrap(room.seating.seat(of: .owl))
        var frame = step([.drop(.duckling, target)])
        while !room.happy && room.tick < 120 { frame = step() }
        XCTAssertTrue(frame.cheer)
        XCTAssertEqual(frame.mode, .arriving)
        let tick = room.tick
        while room.tick < tick + 119 { frame = step(); XCTAssertFalse(frame.cheer) }
        XCTAssertEqual(frame.step, 60)
        var noMove = room
        var completing = rules
        var finishing = feedback
        for _ in 1...120 {
            XCTAssertFalse(completing.finished(noMove))
            noMove.advance()
            completing.observe(noMove)
            frame = finishing.observe(noMove, settled: completing.settledTicks)
        }
        XCTAssertEqual(frame.step, 120)
        XCTAssertTrue(completing.finished(noMove))
        let back = try XCTUnwrap(room.seating.seat(of: .owl))
        frame = step([.drop(.duckling, back)])
        XCTAssertEqual(frame.mode, .draining)
        for _ in 0..<6 { frame = step() }
        XCTAssertTrue((1..<60).contains(frame.step))
        for _ in 0..<30 { frame = step() }
        XCTAssertEqual(frame.mode, .hidden)
        XCTAssertEqual(frame.step, 0)
    }

    func testStopFourWarningAndHurryFollowActualSideChanges() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first { $0.id == 4 })
        var room = State(stage: stage, commitGuard: false)
        var rules = RideRules()
        var feedback = ArrivalFeedback()
        var cheers = 0
        func step(_ input: [InputEvent] = []) {
            room.advance(input)
            rules.observe(room)
            let frame = feedback.observe(room, settled: rules.settledTicks)
            if frame.cheer { cheers += 1 }
            if RideRules.canFastForward(room) { XCTAssertEqual(frame.mode, .stretch) }
        }
        let route = try XCTUnwrap(Solver.path(room, depth: 4))
        for move in route {
            step([.drop(move.mover, move.to)])
            while !room.swaps.isEmpty || !room.buffered.isEmpty { step() }
        }
        XCTAssertTrue(RideRules.canFastForward(room))
        XCTAssertEqual(cheers, 1)
        while room.tick < 1679 { step() }
        XCTAssertNil(ArrivalFeedback.nextView(room))
        step()
        XCTAssertEqual(ArrivalFeedback.nextView(room)?.side, .right)
        while room.tick < 1800 { step() }
        XCTAssertNil(ArrivalFeedback.nextView(room))
        XCTAssertFalse(room.happy)
        while room.tick < 3480 { step() }
        XCTAssertEqual(ArrivalFeedback.nextView(room)?.side, .left)
        while room.tick < 3600 { step() }
        XCTAssertTrue(room.happy)
        XCTAssertEqual(cheers, 2)
        while rules.settledTicks < 150 && room.tick < 4000 { step() }
        XCTAssertEqual(feedback.observe(room, settled: rules.settledTicks).step, 60)
        while rules.settledTicks < 300 && room.tick < 4250 { step() }
        XCTAssertTrue(rules.finished(room))
        XCTAssertEqual(feedback.observe(room, settled: rules.settledTicks).step, 120)
    }
}
