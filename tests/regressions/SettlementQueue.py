"""INV-200. Replay delivery order and queue persistence against the real PassStore in a Swift test double."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[2]
store = (root / "app/PassStore.swift").read_text()
policy = (root / "stageio/DailySeat.swift").read_text()
# Supply just the Apple types in a throwaway executable. Product, receipt, entitlement
# and queue are separate objects. Never compile these stand-ins into the app target.
fixture = r"""
import Foundation

enum VerificationResult<T> { case verified(T), unverified(T, Error) }
enum StoreKitError: Error { case userCancelled }
struct AppStore { static func sync() async throws {} }
struct Product {
    enum PurchaseResult { case pending, userCancelled, success(VerificationResult<Transaction>) }
    enum Kind { case nonConsumable }
    let id = "ai.foxforgestudio.SeatSwarm.fullJourney"
    let displayPrice = "$5.99"
    let type: Kind = .nonConsumable
    static func products(for: [String]) async throws -> [Product] { [Product()] }
    func purchase() async throws -> PurchaseResult { .pending }
}
struct Transaction {
    typealias V = VerificationResult<Transaction>
    let productID = Product().id
    let productType = Product.Kind.nonConsumable
    let id: UInt64 = 0
    var purchaseDate = Date(timeIntervalSince1970: 1797643852.746)
    var revocationDate: Date?
    @MainActor static var queue = [V]()
    @MainActor static var owned = [V]()
    @MainActor static var acknowledgements = 0
    @MainActor static var sales = 0
    @MainActor static var mode = ""
    @MainActor static var updates = AsyncStream<V>.makeStream().stream
    @MainActor static var currentEntitlements: AsyncStream<V> { snapshot(owned) }
    @MainActor static var unfinished: AsyncStream<V> { snapshot(queue) }
    static func snapshot(_ rows: [V]) -> AsyncStream<V> {
        AsyncStream { c in
            for row in rows { c.yield(row) }
            c.finish()
        }
    }
    @MainActor func finish() async {
        Self.acknowledgements += 1
        if Self.acknowledgements == 1 {
            switch Self.mode {
            case "persist", "updateFirst": return
            case "propagate":
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    Self.queue = []
                }
                return
            case "changed":
                Self.queue = [.verified(Transaction(purchaseDate: purchaseDate.addingTimeInterval(1)))]
                return
            case "revoked":
                Self.queue = [.verified(Transaction(revocationDate: Date()))]
                return
            case "unverifiedQueue":
                Self.queue = [.unverified(self, StoreKitError.userCancelled)]
                return
            default: break
            }
        }
        if Self.mode != "unresolved" { Self.queue = [] }
    }
}
@main @MainActor struct Probe {
    static func pause() async { try? await Task.sleep(nanoseconds: 10_000_000) }
    static func main() async {
        typealias T = Transaction
        let grant = T.V.verified(T())
        for mode in ["persist", "updateFirst", "normal", "duplicate", "propagate", "pending",
                     "unverified", "changed", "revoked", "unverifiedQueue", "unresolved"] {
            let (stream, sender) = AsyncStream<T.V>.makeStream()
            T.queue = []; T.owned = []; T.mode = mode; T.updates = stream
            T.acknowledgements = 0; T.sales = 0
            PassStore.resetTestHistory()
            let store = PassStore(arguments: ["-store"], purchase: { _ in
                T.sales += 1
                if mode == "pending" { sender.yield(grant); return .pending }
                if mode == "unverified" { return .success(.unverified(T(), StoreKitError.userCancelled)) }
                T.owned = [grant]; T.queue = [grant]
                if mode == "updateFirst" {
                    sender.yield(grant)
                    for _ in 0..<100 {
                        if T.acknowledgements == 1 { break }
                        await pause()
                    }
                    precondition(T.acknowledgements == 1, "update did not claim the purchase first")
                }
                if mode == "duplicate" { sender.yield(grant); sender.yield(grant) }
                return .success(grant)
            })
            store.start()
            store.request(restore: false)
            for _ in 0..<500 {
                if !store.busy { break }
                await pause()
            }
            precondition(!store.busy && T.sales == 1)
            if mode == "pending" {
                await pause()
                precondition(!store.entitlement.grantsAccess && T.acknowledgements == 0)
                T.owned = [grant]; T.queue = [grant]; sender.yield(grant)
                for _ in 0..<100 {
                    if !store.finishedIDs.isEmpty { break }
                    await pause()
                }
            }
            if mode == "propagate" { for _ in 0..<16 { await pause() } }
            await PassStore.closeTestHistory()
            let verified = mode != "unverified"
            let persistent = ["persist", "updateFirst", "unresolved"].contains(mode)
            let unresolved = ["changed", "revoked", "unverifiedQueue", "unresolved"].contains(mode)
            print(mode, "sales", T.sales, "calls", T.acknowledgements, "remaining", T.queue.count)
            precondition(T.acknowledgements == (verified ? persistent ? 2 : 1 : 0), mode)
            precondition(store.entitlement.grantsAccess == verified && T.queue.isEmpty != unresolved, mode)
            precondition(store.finishedIDs.count == (verified ? 1 : 0), mode)
        }
    }
}
"""
with tempfile.TemporaryDirectory() as temp:
    target = Path(temp)
    (target / 'Store.swift').write_text(store.replace('    import StoreKit\n', ''))
    (target / 'Policy.swift').write_text(policy[policy.index('public enum EntitlementEvent:'):
                                               policy.index('public struct EngagementPolicy:')])
    (target / 'Fixture.swift').write_text(fixture)
    subprocess.run(['swiftc', '-swift-version', '5', '-parse-as-library', '-D', 'DEBUG',
                    'Store.swift', 'Policy.swift', 'Fixture.swift', '-o', 'probe'], cwd=target, check=True)
    subprocess.run([str(target / 'probe')], cwd=target, check=True, timeout=45)
print("PASS Swift settlement queue fixture. Native StoreKit still requires hosted testing.")
