import XCTest

@testable import SeatCore

final class CoyoteTests: XCTestCase {
    func testRejectInvalidWindows() {
        for bad in [Int.min, -1, 0, 31, Int.max] {
            for index in 0..<4 {
                var fields = [9, 12, 15, 7]
                fields[index] = bad
                XCTAssertThrowsError(
                    try Tuning(
                        bufferTicks: fields[0],
                        confirmTicks: fields[1], cancelTicks: fields[2],
                        seatGraceTicks: fields[3], animTicks: 24))
            }
        }
    }

    func testEdges() throws {
        for flag in flags {
            for (confirm, cancel, animation) in [(7, 9, 18), (12, 15, 24), (18, 21, 30)] {
                let tuning = try Tuning(
                    bufferTicks: 9, confirmTicks: confirm, cancelTicks: cancel,
                    seatGraceTicks: 7, animTicks: animation)
                let start = State(tuning: tuning, commitGuard: flag)
                let (who, first, second) = try firstPair(start)
                func exercise(_ event: InputEvent, delay: Int) -> State {
                    var trial = start
                    trial.advance([.drop(who, first)])
                    trial.waitTicks(delay - 1)
                    trial.advance([event])
                    if event == .confirm(who) {
                        XCTAssertEqual(trial.swaps.first?.confirmed, delay <= confirm)
                    }
                    trial.waitTicks(maxLatency - delay)
                    XCTAssertTrue(trial.idle)
                    XCTAssertLessThanOrEqual(trial.metrics.maxLatency, maxLatency)
                    return trial
                }
                for offset in -1...1 {
                    let accepted = offset <= 0
                    let withdrawn = exercise(.cancel(who), delay: cancel + offset)
                    XCTAssertEqual(withdrawn.metrics.cancelled, accepted ? 1 : 0)
                    XCTAssertEqual(withdrawn.metrics.committed, accepted ? 0 : 1)
                    let adjusted = exercise(.retarget(who, second), delay: confirm + offset)
                    XCTAssertEqual(adjusted.seating.seat(of: who), accepted ? second : first)
                    XCTAssertEqual(adjusted.metrics.retargeted, accepted ? 1 : 0)
                    let confirmed = exercise(.confirm(who), delay: confirm + offset)
                    XCTAssertEqual(confirmed.seating.seat(of: who), first)
                    XCTAssertEqual(confirmed.metrics.committed, 1)
                }
            }
        }
    }
}
