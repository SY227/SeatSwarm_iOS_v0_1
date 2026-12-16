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
