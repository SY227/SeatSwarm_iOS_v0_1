import Foundation
import SeatCore
import StageIO
import XCTest

/// Independent SE reference transform, in UIKit points. The native tour also
/// checks the inverse transform of the actual SpriteKit nodes.
enum SEProjection {
    static let frame = CGRect(x: 113, y: 62, width: 441, height: 308)
    static let scale: CGFloat = 667 * 0.66 / 1849
    static let height = 236 * scale

    static func foot(_ seat: Cushion) -> CGPoint {
        CGPoint(
            x: frame.midX + (CGFloat(seat.x) - 924.5) * scale,
            y: frame.midY + (CGFloat(seat.y) + 112 - 600) * scale)
    }
}

final class FloorProjectionTests: XCTestCase {
    func testINV50ProjectedSeatTargets() throws {
        for stage in try StageCatalog.load() {
            var targets: [CGRect] = []
            for seat in stage.graph.seats {
                let foot = SEProjection.foot(seat)
                let size = SEProjection.height
                let frame = CGRect(
                    x: foot.x - size / 2, y: foot.y - 112 * SEProjection.scale - size / 2,
                    width: size, height: size)
                XCTAssertGreaterThanOrEqual(size, 56)
                XCTAssertTrue(SEProjection.frame.contains(frame), "Stage \(stage.id)")
                for other in targets {
                    let common = frame.intersection(other)
                    if !common.isNull {
                        XCTAssertLessThanOrEqual(common.width * common.height, size * size * 0.05)
                    }
                }
                targets.append(frame)
            }
        }
    }

    func testINV57ViewportHasAPersistentMask() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("app")
        guard FileManager.default.fileExists(atPath: app.path) else {
            throw XCTSkip("The mutation-only package does not ship the iOS target.")
        }
        let source = try String(
            contentsOf: app.appendingPathComponent("Render/Gameplay/DioramaCamera.swift"), encoding: .utf8)
        XCTAssertTrue(source.contains("SKCropNode()"))
        XCTAssertTrue(source.contains("maskNode = aperture"))
        XCTAssertTrue(source.contains("max(0.85, pinchScale * scale)"))
        XCTAssertFalse(source.contains("1.85"))
    }
}
