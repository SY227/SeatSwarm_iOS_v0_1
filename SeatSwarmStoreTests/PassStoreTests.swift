import Foundation
import StoreKit
import StoreKitTest
import UIKit
import XCTest
@testable import SeatSwarm

/// A single Xcode test storefront is shared by the host and all cases. Run serially.
@MainActor
final class PassStoreTests: XCTestCase {
    private let unavailable =
        "The App Store is unavailable or could not verify this pass. Your journey is saved. Try again later."

    private static var session: SKTestSession?
    private static let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString, isDirectory: true)

    private func storefront() async throws -> SKTestSession {
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            XCTAssertFalse(scene.windows.contains { $0.rootViewController is RideController })
        }
        let source = try XCTUnwrap(Bundle(for: PassStoreTests.self).url(forResource: "Journey", withExtension: "storekit"))
        // A process has one local storefront. Keep its configuration URL
        // alive for all serial cases. A new host gets its own private copy.
        let files = FileManager.default
        let url = Self.directory.appendingPathComponent("Journey.storekit")
        let catalog = try Data(contentsOf: source)
        try files.createDirectory(at: Self.directory, withIntermediateDirectories: true)
        // SKTestSession may persist its overrides to disk. Restore the
        // pristine input for this case before resetting the shared session.
        // Keep the same file open under the active session. Only restore
        // bytes if the session actually persisted an override.
        if (try? Data(contentsOf: url)) != catalog { try catalog.write(to: url) }
        guard files.isWritableFile(atPath: url.path), try Data(contentsOf: url) == catalog else {
            XCTFail("The writable local catalog did not match the bundled test product.")
            throw URLError(.cannotCreateFile)
        }
        let os = ProcessInfo.processInfo.operatingSystemVersion
        print("INV-158 writable catalog verified on iOS \(os.majorVersion).\(os.minorVersion)")
        let session: SKTestSession
        if let current = Self.session {
            session = current
        } else {
            session = try SKTestSession(contentsOf: url)
            Self.session = session
        }
        session.resetToDefaultState()
        session.disableDialogs = true
        guard session.disableDialogs else {
            XCTFail("StoreKit Test could not activate the local storefront. No purchase attempted.")
            throw URLError(.cannotLoadFromNetwork)
        }
        print("INV-166 storefront active")
        session.clearTransactions()
        session.storefront = "USA"
        XCTAssertEqual(session.storefront, "USA")
        session.askToBuyEnabled = false
        addTeardownBlock { @MainActor in
            await PassStore.closeTestHistory()
            for await result in Transaction.unfinished {
                let receipt = result.unsafePayloadValue
                if receipt.productID == PassStore.productID {
                    print("Unfinished at teardown", receipt.id, receipt.purchaseDate.timeIntervalSince1970)
                }
            }
            session.clearTransactions()
            session.resetToDefaultState()
        }
        // A reset is complete only after the catalog, receipt, history and
        // pending queue agree. Never consume or finish an item from the fixture.
        try await waitForCatalog(owned: false, session: session)
        PassStore.resetTestHistory()
        return session
    }

    private func waitForCatalog(owned: Bool, session: SKTestSession? = nil) async throws {
        var stableReads = 0
        for _ in 0..<100 {
            var current = false
            for await result in Transaction.currentEntitlements {
                if case .verified(let tx) = result, tx.productID == PassStore.productID, tx.revocationDate == nil {
                    current = true
                }
            }
            let inCatalog = session?.allTransactions().contains { $0.productIdentifier == PassStore.productID }
            var outstanding = false
            if !owned && session != nil {
                for await item in Transaction.unfinished {
                    if item.unsafePayloadValue.productID == PassStore.productID { outstanding = true }
                }
                for await item in Transaction.all {
                    if item.unsafePayloadValue.productID == PassStore.productID { outstanding = true }
                }
            }
            if !outstanding && current == owned && (inCatalog == nil || inCatalog == owned) {
                stableReads += 1
                if stableReads == 3 { return }
            } else {
                stableReads = 0
            }
            try await Task.sleep(nanoseconds: 150_000_000)
        }
        XCTFail("Local StoreKit history did not converge before the next assertion")
        throw URLError(.timedOut)
    }

    private func gated(_ store: PassStore, _ stop: Int = 9) -> Bool {
        EngagementPolicy.requiresPass(
            for: stop, daily: false, tour: false, storyFlow: true, entitlement: store.entitlement, inRoom: false)
    }

    private func waitFor(_ reason: String, until ready: () -> Bool) async throws {
        for _ in 0..<900 {
            if ready() { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTFail("StoreKit timed out waiting for \(reason)")
        throw URLError(.timedOut)
    }

    private func request(_ store: PassStore, restore: Bool = false) async throws -> [String] {
        var messages: [String] = []
        store.message = { messages.append($0) }
        defer { store.message = nil }
        store.request(restore: restore)
        try await waitFor("the request to finish") { !store.busy }
        return messages
    }

    // Updates can reach more than one listener in a hosted test. Observe the
    // actual storefront before clearing its test history in teardown.
    private func settled() async throws {
        var emptyReads = 0
        for _ in 0..<100 {
            var remaining = 0
            for await result in Transaction.unfinished {
                if result.unsafePayloadValue.productID == PassStore.productID { remaining += 1 }
            }
            emptyReads = remaining == 0 ? emptyReads + 1 : 0
            if emptyReads == 3 {
                print("StoreKit settlement checked before teardown. No unfinished journey transactions.")
                return
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTFail("Full Journey still has an unfinished transaction")
    }

    private func purchase(_ store: PassStore) async throws {
        let replies = try await request(store)
        XCTAssertEqual(replies, [])
        XCTAssertEqual(store.entitlement, .fullJourney)
        try await waitForCatalog(owned: true)
        try await settled()
    }

    // Observe the host's files without writing synthetic data over a player's save.
    private func progress() -> [Data?] {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return ["Journey.json", "PausedRide.json"].map { try? Data(contentsOf: docs.appendingPathComponent($0)) }
    }

    // INV-171. Stop the original app instance immediately before acknowledgement.
    // The purchase is real and must appear in StoreKit's unfinished sequence.
    private func interruptedPurchase() async throws -> UInt64 {
        let store = PassStore(arguments: ["-store"])
        var interrupted: UInt64?
        store.interruptBeforeFinish = { interrupted = $0 }
        let replies = try await request(store)
        XCTAssertEqual(replies, [])
        XCTAssertTrue(store.entitlement.grantsAccess)
        let id = try XCTUnwrap(interrupted)
        try await waitForCatalog(owned: true)
        for await result in Transaction.unfinished {
            if case .verified(let receipt) = result, receipt.productID == PassStore.productID, receipt.id == id {
                return id
            }
        }
        XCTFail("INV-171 fixture did not create a verified unfinished transaction")
        throw URLError(.cannotParseResponse)
    }

    func testUnfinishedAtLaunchIsSettled() async throws {
        let session = try await storefront()
        let id = try await interruptedPurchase()
        let store = PassStore(arguments: ["-store"])
        // Stop after the launch drain. Updates and refresh cannot mask a removed drain.
        var completed = false
        store.afterIsolatedDrain = { completed = true }
        store.start()
        try await waitFor("the initial unfinished scan") { completed }
        guard store.finishedIDs == [id] else {
            XCTFail("INV-171 launch did not settle the unfinished transaction")
            return
        }
        XCTAssertFalse(gated(store))
        XCTAssertEqual(session.allTransactions().count, 1)
        try await settled()
    }

    func testRefreshFinishesVerifiedEntitlement() async throws {
        let session = try await storefront()
        let id = try await interruptedPurchase()
        let store = PassStore(arguments: ["-store"], synchronize: {})
        // No start() or network operation. Only the cached entitlement scan can settle.
        let replies = try await request(store, restore: true)
        guard store.finishedIDs == [id] else {
            XCTFail("INV-171 refresh did not settle the unfinished transaction")
            return
        }
        XCTAssertEqual(replies, ["Your full journey is restored."])
        XCTAssertFalse(gated(store))
        let repeated = try await request(store, restore: true)
        XCTAssertEqual(repeated, replies)
        XCTAssertEqual(store.finishedIDs, [id])
        XCTAssertEqual(session.allTransactions().count, 1)
        try await settled()
    }

    func testPurchaseOpensStopNine() async throws {
        let session = try await storefront()
        let store = PassStore(arguments: ["-store"])
        #if DEBUG
            let preview = PassStore(arguments: [])
            XCTAssertEqual(preview.entitlement, .preview)
            XCTAssertFalse(gated(preview))
        #endif
        XCTAssertTrue(gated(store))
        XCTAssertFalse(gated(store, 8))
        var opened = false
        store.change = { [weak store] in
            if let store, !store.busy, store.entitlement == .fullJourney { opened = true }
        }
        store.start()
        try await waitFor("localized price") { store.price != nil }
        let products = try await Product.products(for: [PassStore.productID])
        XCTAssertEqual(store.price, try XCTUnwrap(products.first).displayPrice)
        try await purchase(store)
        XCTAssertTrue(opened)
        XCTAssertFalse(gated(store))
        XCTAssertEqual(session.allTransactions().filter { $0.productIdentifier == PassStore.productID }.count, 1)
    }

    func testTicketTapStartsThePaidRoom() async throws {
        let session = try await storefront()
        let controller = RideController()
        let stages = try StageCatalog.load()
        controller.journey = Journey(validatedStages: stages)
        XCTAssertTrue(controller.journey.send(.elapsed))
        for stage in stages.prefix(8) {
            let ticks = stage.duration
            XCTAssertTrue(controller.journey.send(.finish(happyTicks: ticks, elapsed: ticks, swaps: 1)))
        }
        XCTAssertTrue(controller.journey.send(.elapsed))
        XCTAssertEqual(controller.journey.screen, .stage(9))
        let progress = try controller.journey.encoded()
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 874, height: 402)
        controller.presentPage(.stage(9))
        XCTAssertNotEqual(controller.game.bus.stage.id, 9)
        let card = try XCTUnwrap(controller.view.subviews.compactMap { $0 as? RideCard }.first)
        let ticket = try XCTUnwrap(card.panel.subviews.compactMap { $0 as? JourneyTicket }.first)
        let scroll = try XCTUnwrap(ticket.subviews.compactMap { $0 as? UIScrollView }.first)
        let buy = try XCTUnwrap(scroll.subviews.first { $0.accessibilityIdentifier == "journey.buy" } as? UIButton)
        buy.sendActions(for: .touchUpInside)
        try await waitFor("the pending room to open after checkout") { controller.game.bus.stage.id == 9 }
        XCTAssertNil(card.superview)
        XCTAssertEqual(try controller.journey.encoded(), progress)
        XCTAssertEqual(session.allTransactions().filter { $0.productIdentifier == PassStore.productID }.count, 1)
        try await settled()
    }

    func testRestoreOwned() async throws {
        let session = try await storefront()
        try await purchase(PassStore(arguments: ["-store"]))
        try await waitForCatalog(owned: true, session: session)
        let second = PassStore(arguments: ["-store"])
        let replies = try await request(second, restore: true)
        XCTAssertEqual(replies, ["Your full journey is restored."])
        XCTAssertFalse(gated(second))
    }

    func testRestoreEmpty() async throws {
        _ = try await storefront()
        let store = PassStore(arguments: ["-store"])
        let replies = try await request(store, restore: true)
        XCTAssertTrue(gated(store))
        XCTAssertEqual(replies, ["No full journey was found for this Apple Account."])
    }

    private func requireLocalProduct() async throws {
        for _ in 0..<100 {
            let products = try await Product.products(for: [PassStore.productID])
            if let product = products.first {
                guard products.count == 1, product.id == PassStore.productID, product.type == .nonConsumable
                else { throw URLError(.badServerResponse) }
                return
            }
            try await Task.sleep(nanoseconds: 150_000_000)
        }
        XCTFail("No Full Journey product in the local test storefront")
        throw URLError(.timedOut)
    }

    // Test the exact StoreKit result at the checkout boundary without driving Apple UI.
    func testCancelIsSilent() async throws {
        let session = try await storefront()
        let before = progress()
        var calls = 0
        let store = PassStore(arguments: ["-store"], purchase: { _ in
            calls += 1
            return .userCancelled
        })
        // Empty transaction history does not imply the test product is available.
        // Start the store exactly as the journey does and await its real price.
        // Never reissue the checkout request or replay a failed cancellation.
        try await requireLocalProduct()
        store.start()
        try await waitFor("the initial Full Journey product") { store.price != nil }
        let replies = try await request(store)
        XCTAssertEqual(calls, 1)
        XCTAssertTrue(gated(store))
        XCTAssertEqual(replies, [])
        XCTAssertTrue(session.allTransactions().isEmpty)
        XCTAssertEqual(progress(), before)
    }

    private func logUnfinished(_ phase: String) async {
        var ids = [String]()
        for await item in Transaction.unfinished {
            let receipt = item.unsafePayloadValue
            if receipt.productID == PassStore.productID {
                ids.append("\(receipt.id)@\(receipt.purchaseDate.timeIntervalSince1970)")
            }
        }
        print("Ask to Buy", phase, "unfinished", ids)
    }

    func testPendingThenApproved() async throws {
        let session = try await storefront()
        session.askToBuyEnabled = true
        let store = PassStore(arguments: ["-store"])
        store.start()
        let replies = try await request(store)
        XCTAssertTrue(gated(store))
        XCTAssertEqual(replies, ["Waiting for purchase approval."])
        let pending = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == PassStore.productID })
        await logUnfinished("before approval")
        XCTAssertTrue(store.finishedIDs.isEmpty)
        XCTAssertTrue(gated(store))
        try session.approveAskToBuyTransaction(identifier: pending.identifier)
        await logUnfinished("after approval")
        try await waitFor("approval through Transaction.updates") { !self.gated(store) }
        try await waitForCatalog(owned: true, session: session)
        try await settled()
        await logUnfinished("after settlement")
        XCTAssertEqual(store.finishedIDs.count, 1)
    }

    func testPurchaseFailure() async throws {
        _ = try await storefront()
        let before = progress()
        var attempted = false
        let store = PassStore(arguments: ["-store"], purchase: { _ in
            attempted = true
            throw Product.PurchaseError.purchaseNotAllowed
        })
        let replies = try await request(store)
        XCTAssertTrue(attempted)
        XCTAssertTrue(gated(store))
        XCTAssertEqual(replies, [unavailable])
        XCTAssertEqual(progress(), before)
    }

    // The simulator's local receipt is real. Only the network error is injected.
    // Airplane-mode launch on a physical iPhone is a distinct device check.
    func testOfflineKnownAndNew() async throws {
        _ = try await storefront()
        var attempts = 0
        func offlineStore() -> PassStore {
            PassStore(
                arguments: ["-store"],
                purchase: { _ in
                    attempts += 1
                    throw StoreKitError.networkError(URLError(.notConnectedToInternet))
                },
                synchronize: { XCTFail("No sync without Restore") })
        }
        let fresh = offlineStore()
        let replies = try await request(fresh)
        XCTAssertEqual(replies, [unavailable])
        XCTAssertTrue(gated(fresh))
        try await purchase(PassStore(arguments: ["-store"]))
        let returning = offlineStore()
        returning.message = { _ in XCTFail("No unsolicited launch message") }
        returning.start()
        try await waitFor("the cached entitlement") { !self.gated(returning) }
        XCTAssertEqual(attempts, 1)
        XCTAssertNil(returning.price)
    }

    func testAlreadyOwned() async throws {
        let session = try await storefront()
        try await purchase(PassStore(arguments: ["-store"]))
        let ids = session.allTransactions().map(\.identifier)
        let returning = PassStore(arguments: ["-store"], purchase: { _ in
            XCTFail("A known owner must never enter checkout a second time")
            return .userCancelled
        })
        try await purchase(returning)
        try await purchase(returning)
        XCTAssertEqual(session.allTransactions().map(\.identifier), ids)
        XCTAssertFalse(gated(returning, 48))
    }

    func testRefundRelocks() async throws {
        let session = try await storefront()
        let store = PassStore(arguments: ["-store"])
        store.start()
        try await purchase(store)
        try await waitForCatalog(owned: true, session: session)
        let before = progress()
        let sale = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == PassStore.productID })
        try session.refundTransaction(identifier: sale.identifier)
        try await waitFor("verified revocation") { self.gated(store) }
        try await waitForCatalog(owned: false)
        try await settled()
        for stop in 1...48 { XCTAssertEqual(gated(store, stop), stop > 8) }
        XCTAssertEqual(progress(), before)
    }

    func testRestoreFailurePreservesOwnership() async throws {
        _ = try await storefront()
        let store = PassStore(arguments: ["-store"], synchronize: {
            throw StoreKitError.networkError(URLError(.notConnectedToInternet))
        })
        try await purchase(store)
        let replies = try await request(store, restore: true)
        XCTAssertEqual(replies, [unavailable])
        XCTAssertFalse(gated(store))
    }
}
