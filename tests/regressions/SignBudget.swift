import Foundation
import SeatFlow
import XCTest
@testable import SeatCore

/// A synthetic stress room lives only in the tests. This keeps its extra
/// anchors out of the campaign catalog, the seat graph and saved progress.
final class SignBudgetTests: XCTestCase {
    func testINV69LayoutBudget() {
        var rng = RNG(seed: 685)
        var samples = [UInt64]()
        let draws = deep ? 10000 : 2000
        for frame in 0..<(draws + 20) {
            let width = frame.isMultiple(of: 2) ? 441 : 900
            let height = width == 441 ? 308 : 720
            let size = width == 441 ? 24 : 46
            let count = 1 + rng.next(12)
            let points = (0..<count).map { _ in
                SignAnchor(
                    x: rng.next(width), foot: rng.next(height) + size, height: size * 2,
                    count: 1 + rng.next(2))
            }
            let start = DispatchTime.now().uptimeNanoseconds
            let output = SignLayout.place(points, width: width, height: height, size: size)
            let elapsed = DispatchTime.now().uptimeNanoseconds - start
            XCTAssertEqual(output.count, count)
            if frame >= 20 { samples.append(elapsed) }
        }
        let p99 = samples.sorted()[(samples.count * 99 + 99) / 100 - 1]
        print("INV-69 SignLayout.place \(draws) draws, up to twelve riders, p99 \(p99) ns")
        #if !DEBUG
            XCTAssertLessThanOrEqual(p99, 1000000)
        #endif
    }

    func testStressRoomWithTwoHundredRiders() {
        let cache = SignCache()
        var points = [SignAnchor]()
        for i in 0..<200 {
            points.append(
                SignAnchor(
                    x: (i % 20) * 80 + 40, foot: (i / 20) * 86 + 80, height: 48,
                    count: i < 48 ? 1 + i % 2 : 0))
        }
        let start = DispatchTime.now().uptimeNanoseconds
        var signs = 0
        for _ in 0..<300 {
            let placed = cache.place(points, width: 1600, height: 860, size: 22)
            signs += placed.filter { $0.area > 0 }.count
        }
        let duration = DispatchTime.now().uptimeNanoseconds - start
        XCTAssertEqual(signs, 300 * 48)
        XCTAssertEqual(cache.recomputations, 1)
        print("S-D 200 riders, 48 signs, 300 frames, \(cache.recomputations) placements in \(duration) ns")
    }
}
