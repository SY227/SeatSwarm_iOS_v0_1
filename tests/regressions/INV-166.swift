import Foundation
import XCTest

/// The sentinel may classify a setup failure only before any transaction operation.
final class StorefrontSetupTests: XCTestCase {
    func testINV166HostVerifiesSetupBeforeTransactions() throws {
        let folder = StageFixtures.root.appendingPathComponent("SeatSwarmStoreTests")
        let file = folder.appendingPathComponent("PassStoreTests.swift")
        let source = try String(contentsOf: file, encoding: .utf8)
        let start = try XCTUnwrap(source.range(of: "func storefront()"))
        let end = try XCTUnwrap(source.range(of: "func waitForCatalog("))
        let setup = source[start.upperBound..<end.lowerBound]
        let guardPoint = try XCTUnwrap(setup.range(of: "guard session.disableDialogs else"))
        let failure = try XCTUnwrap(setup.range(of: "No purchase attempted."))
        let active = try XCTUnwrap(setup.range(of: "INV-166 storefront active"))
        let reset = try XCTUnwrap(setup.range(of: "session.clearTransactions()"))
        XCTAssertLessThan(guardPoint.lowerBound, failure.lowerBound)
        XCTAssertLessThan(failure.lowerBound, active.lowerBound)
        XCTAssertLessThan(active.lowerBound, reset.lowerBound)
        XCTAssertFalse(setup.contains("purchase("))
        XCTAssertFalse(setup.contains("request("))
        XCTAssertEqual(source.components(separatedBy: "try await storefront()").count - 1, 11)
    }
}
