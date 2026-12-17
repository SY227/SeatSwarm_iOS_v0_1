import SeatCore
import SeatFlow
import StageIO
import XCTest

final class MoveReceiptTests: XCTestCase {
    private func check(_ room: State, _ expected: Int) {
        let receipt = MoveReceipt(room)
        let words = expected == 1 ? "1 move" : "\(expected) moves"
        XCTAssertEqual(receipt.moves, expected)
        XCTAssertEqual(receipt.par, room.stage.lanterns.moves)
        XCTAssertEqual(receipt.spoken, words)
        XCTAssertTrue(receipt.completion.hasPrefix(words + " · par \(receipt.par)"))
        XCTAssertEqual(receipt.slots.filter(receipt.punched).count, expected)
        XCTAssertEqual(receipt.slots.filter(receipt.dotted).count, receipt.par)
    }

    /// Each isolated drop gets its own undo point. A rejected drop and an
    /// uncommitted hover must never spend a punch or erase an earlier one.
    func testINV154RandomCommitUndoAndRedo() throws {
        var rng = RNG(seed: 154)
        var commits = 0
        var rewinds = 0
        var redos = 0
        for stage in try StageCatalog.load() {
            var room = State(stage: stage, commitGuard: false)
            var rules = RideRules()
            var history = RideHistory()
            var commands = [Command]()
            var expected = 0
            var retry: InputEvent?
            check(room, expected)
            for _ in 0..<48 {
                if history.depth > 0 && rng.next(4) == 0 {
                    let prior = commands.count
                    let saved = commands
                    (room, rules) = try XCTUnwrap(history.rewind(commands: &commands))
                    XCTAssertLessThan(commands.count, prior)
                    retry = saved[commands.count].event
                    expected -= 1
                    rewinds += 1
                    check(room, expected)
                    continue
                }
                let drop: InputEvent
                if let again = retry {
                    drop = again
                    retry = nil
                    redos += 1
                } else {
                    let who = stage.cast[rng.next(stage.cast.count)]
                    drop = .drop(who, stage.graph.ids[rng.next(stage.graph.count)])
                }
                commands.append(Command(tick: room.tick + 1, event: drop))
                for offset in 0...room.tuning.animTicks {
                    let input = offset == 0 ? [drop] : []
                    history.willStep(input, state: room, rules: rules)
                    room.advance(input)
                    rules.observe(room)
                    history.didStep(room)
                    expected += room.lastCommits.count
                    commits += room.lastCommits.count
                    XCTAssertEqual(MoveReceipt(room).moves, expected)
                }
                check(room, expected)
            }
        }
        XCTAssertGreaterThan(rewinds, 0)
        XCTAssertGreaterThan(redos, 0)
        print("INV-154 checked \(commits) committed moves, \(rewinds) rewinds and \(redos) replays.")
    }

    func testINV154RecordedUndoAndReplay() throws {
        let stage = try XCTUnwrap(StageCatalog.load().first)
        var room = State(stage: stage, commitGuard: false)
        let target = try XCTUnwrap(room.seating.seat(of: .owl))
        let drop = InputEvent.drop(.duckling, target)
        var commands = [Command]()
        for (input, expected) in [(drop, 1), (InputEvent.undo, 0), (drop, 1)] {
            commands.append(Command(tick: room.tick + 1, event: input))
            room.advance([input])
            for _ in 0..<room.tuning.animTicks { room.advance() }
            check(room, expected)
        }
        XCTAssertEqual(room.metrics.committed, 2)
        XCTAssertEqual(room.metrics.undos, 1)
        let replay = Replay(
            stage: stage, seed: room.seed, tuning: room.tuning, commitGuard: false,
            inputs: commands, ticks: room.tick)
        let restored = try replay.reconstructed(stage: stage) { _ in }
        XCTAssertEqual(room.hash, restored.hash)
        XCTAssertEqual(MoveReceipt(room), MoveReceipt(restored))
        check(restored, 1)
    }
}
