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
        let scene = StageFixtures.root.appendingPathComponent("app/AppDelegate.swift")
        let host = try String(contentsOf: scene, encoding: .utf8)
        let shell = try XCTUnwrap(host.range(of: "window.rootViewController = UIViewController()"))
        let app = try XCTUnwrap(host.range(of: "let controller = RideController()"))
        XCTAssertLessThan(shell.lowerBound, app.lowerBound)
        XCTAssertTrue(host.contains("if hosted && process.arguments.contains(\"-store\")"))
        XCTAssertTrue(setup.contains("Self.session = session"))
        XCTAssertTrue(setup.contains("session.storefront = \"USA\""))
        let first = try XCTUnwrap(source.range(of: "func testCancelIsSilent()"))
        let last = try XCTUnwrap(source.range(of: "func testPendingThenApproved()"))
        let cancel = String(source[first.upperBound..<last.lowerBound])
        let ready = try XCTUnwrap(cancel.range(of: "try await requireLocalProduct()"))
        let launch = try XCTUnwrap(cancel.range(of: "store.start()"))
        let price = try XCTUnwrap(cancel.range(of: "store.price != nil"))
        let attempt = try XCTUnwrap(cancel.range(of: "try await request(store)"))
        XCTAssertLessThan(ready.upperBound, launch.lowerBound)
        XCTAssertLessThan(launch.upperBound, price.lowerBound)
        XCTAssertLessThan(price.upperBound, attempt.lowerBound)
        XCTAssertEqual(cancel.components(separatedBy: "request(store)").count - 1, 1)
        XCTAssertTrue(cancel.contains("XCTAssertEqual(calls, 1)"))
    }
}
