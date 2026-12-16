import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class Build5Undo: XCTestCase {
    func testUndoRestoresExactPreGestureHashes() throws {
        let stop = try XCTUnwrap(StageCatalog.load().first)
        var stack = RideHistory()
        var world = State(stage: stop, commitGuard: false)
        var rules = RideRules()
        var before = [UInt64]()
        var commands = [Command]()
        let who = Species.duckling
        for _ in 0..<6 {
            before.append(world.hash)
            let to = try XCTUnwrap(world.graph.ids.first { world.canMove(who, to: $0) })
            let input = InputEvent.drop(who, to)
            commands.append(Command(tick: world.tick + 1, event: input))
            stack.step([input], state: &world, rules: &rules)
            for _ in 0..<(world.tuning.animTicks + 10) {
                stack.step([], state: &world, rules: &rules)
            }
        }
        XCTAssertEqual(stack.depth, 6)
        for hash in before.reversed() {
            (world, rules) = try XCTUnwrap(stack.rewind(commands: &commands))
            XCTAssertEqual(world.hash, hash)
            XCTAssertTrue(commands.allSatisfy { $0.tick <= world.tick })
        }
        XCTAssertTrue(commands.isEmpty)
        XCTAssertNil(stack.rewind(commands: &commands))
    }

    func testCancelledMoveCannotCreateHistory() throws {
        var stack = RideHistory()
        var state = State(commitGuard: false)
        var rules = RideRules()
        let (who, dest, _) = try firstPair(state)
        stack.step([.drop(who, dest)], state: &state, rules: &rules)
        stack.step([.cancel(who)], state: &state, rules: &rules)
        XCTAssertEqual(stack.depth, 0)
    }
}

private extension RideHistory {
    mutating func step(_ inputs: [InputEvent], state: inout State, rules: inout RideRules) {
        willStep(inputs, state: state, rules: rules)
        state.advance(inputs)
        rules.observe(state)
        didStep(state)
    }
}
