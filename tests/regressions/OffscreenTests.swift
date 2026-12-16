import Foundation
import SeatFlow
import StageIO
import XCTest
@testable import SeatCore

final class OffscreenTests: XCTestCase {
    func testMarkerBoundsAndUnhappyOnly() {
        let viewport = Viewport(width: 441, height: 308)
        for dir in [-1, 1] {
            let x = dir * 600
            let list = Species.allCases.map {
                MarkerTarget(rider: $0, x: x, y: 100, unhappy: true)
            }
            let markers = viewport.markers(for: list, lane: 100)
            XCTAssertEqual(markers.count, list.count)
            for (i, marker) in markers.enumerated() {
                let box = marker.gutter.box
                XCTAssertGreaterThanOrEqual(box.height, 22)
                XCTAssertTrue(dir < 0 ? box.right <= -8 : box.x >= 449)
                XCTAssertTrue(box.y >= 0 && box.bottom <= 54)
                for item in markers.prefix(i) { XCTAssertEqual(item.gutter.box.overlap(box), 0) }
            }
        }
        let samples = [
            MarkerTarget(rider: .cat, x: 50, y: 20, unhappy: true),
            MarkerTarget(rider: .duckling, x: 440, y: 308, unhappy: true),
            MarkerTarget(rider: .owl, x: -2, y: 121, unhappy: false),
        ]
        XCTAssertEqual(viewport.markers(for: samples, lane: 100).map(\.rider), [.duckling])
    }

    func testINV87EveryGutterAndClippedRider() {
        // Exercise each edge and each cardinality, including eight clipped
        // riders on the same side and columns with no available width.
        var count = 0
        for lane in 0...400 {
            for width in [88, 175, 176, 211, 320, 441, 904] {
                let viewport = Viewport(width: width, height: 310)
                let play = SignBox(x: 0, y: 0, width: width, height: 310)
                for n in 1...Species.allCases.count {
                    let list = Species.allCases.prefix(n).map { rider in
                        MarkerTarget(rider: rider, x: -1, y: 10, unhappy: true)
                    }
                    let markers = viewport.markers(for: list, lane: lane)
                    XCTAssertEqual(markers.count, n)
                    XCTAssertEqual(Set(markers.map(\.rider)), Set(list.map(\.rider)))
                    for (index, marker) in markers.enumerated() {
                        let b = marker.gutter.box
                        XCTAssertGreaterThanOrEqual(min(b.width, b.height), 22)
                        XCTAssertEqual(play.overlap(b), 0)
                        if lane < 88 {
                            XCTAssertTrue(b.x >= 0 && b.right <= width)
                            XCTAssertTrue(b.y >= -52 && b.bottom <= -8)
                        } else {
                            XCTAssertTrue(b.right <= -8 && b.x >= -8 - lane)
                            XCTAssertTrue(b.y >= 0 && b.bottom <= 54)
                        }
                        for other in markers.prefix(index) {
                            XCTAssertEqual(b.overlap(other.gutter.box), 0)
                        }
                    }
                    count += 1
                }
            }
        }
        XCTAssertEqual(count, 22_456)
        print("INV-87 \(count) arrangements at 401 gutter widths.")
    }

    func testINV87NarrowRegressionSweep() {
        // The v0.5 scan supplied only the failure count. Recreate the
        // missing-lane class with a deterministic independent corpus.
        var random = RNG(seed: 3383)
        for _ in 0..<3383 {
            let width = 176 + random.next(800)
            let viewport = Viewport(width: width, height: 310)
            let lane = random.next(88)
            let list = Species.allCases.map { rider in
                MarkerTarget(
                    rider: rider, x: random.next(width + 240) - 120, y: random.next(550) - 120,
                    unhappy: random.next(2) == 0)
            }
            let expected = list.filter { $0.unhappy && !viewport.includes($0) }
            let actual = viewport.markers(for: list, lane: lane)
            XCTAssertEqual(actual.map(\.rider), expected.map(\.rider))
        }
    }

    func testSignScaleAndDirtyCache() {
        XCTAssertEqual(SignLayout.height(for: 56, tablet: false), 24)
        XCTAssertEqual(SignLayout.height(for: 56, tablet: true), 30)
        XCTAssertEqual(SignLayout.height(for: 34, tablet: false), 22)
        let cache = SignCache()
        for f in 0..<300 {
            let changed = f >= 150
            let anchor = SignAnchor(x: changed ? 220 : 160, foot: 134, height: 56, count: 2)
            let box = cache.place([anchor], width: 441, height: 308, size: 24)[0]
            XCTAssertEqual(box.x + box.width / 2, anchor.x)
        }
        XCTAssertEqual(cache.recomputations, 2)
    }

    func testOffscreenSweeps() throws {
        let stages = try StageCatalog.load()
        var rng = RNG(seed: 6365)
        var views = 0
        var count = 0
        for stage in stages {
            let room = State(stage: stage)
            for (width, height, lane) in [(441, 308, 100), (465, 300, 125), (904, 940, 150)] {
                let viewport = Viewport(width: width, height: height)
                for zoom in [100, 155, 180] {
                    let divisor = 184900
                    let scale = width * zoom
                    for _ in 0..<200 {
                        let cx = rng.next(1849), cy = rng.next(1200)
                        var targets = [MarkerTarget]()
                        var expected = Set<Species>()
                        for rider in stage.cast {
                            let id = try XCTUnwrap(room.seating.seat(of: rider))
                            let seat = room.graph[id]
                            let x = (seat.x - cx) * scale / divisor + width / 2
                            let y = (seat.y - cy) * scale / divisor + height / 2
                            let unhappy = room.rules(rider).contains {
                                $0.need && !room.satisfied($0.preference, for: rider)
                            }
                            targets.append(MarkerTarget(rider: rider, x: x, y: y, unhappy: unhappy))
                            if unhappy && !(x >= 0 && x < width && y >= 0 && y < height) {
                                expected.insert(rider)
                            }
                        }
                        let markers = viewport.markers(for: targets, lane: lane)
                        XCTAssertEqual(markers.count, expected.count)
                        XCTAssertEqual(Set(markers.map(\.rider)), expected)
                        for mark in markers {
                            let box = mark.gutter.box
                            XCTAssertTrue(box.right <= -8 || box.x >= width + 8)
                            XCTAssertTrue(box.y >= 0 && box.bottom <= 54)
                        }
                        count += markers.count
                        views += 1
                    }
                }
            }
        }
        XCTAssertEqual(views, 86400)
        print("INV-65 \(views) camera positions. \(count) unhappy riders outside, one pip each.")
    }
}
