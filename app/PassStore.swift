import Foundation

#if SEAT_ARCADE
    @MainActor
    final class PassStore {
        var change: (() -> Void)?
        var message: ((String) -> Void)?
        let entitlement = Entitlement.arcade
        let busy = false
        var price: String? { nil }
        func start() {}
        func request(restore: Bool) {}
    }
#else
    import StoreKit

    /// The purchase gates entry only. The store never owns or rewrites journey data.
    @MainActor
    final class PassStore {
        static let productID = "ai.foxforgestudio.SeatSwarm.fullJourney"
        // The store is shared by all scenes. A local test storefront may
        // reuse a numeric transaction ID after its history has been cleared.
        private struct PurchaseKey: Hashable {
            let id: UInt64
            let purchased: Date

            @MainActor func matches(_ transaction: Transaction) -> Bool {
                transaction.id == id && transaction.purchaseDate == purchased
                    && transaction.productID == PassStore.productID
                    && transaction.productType == .nonConsumable
            }
        }
        private static var finishes: [PurchaseKey: Task<Void, Never>] = [:]
        private var listener: Task<Void, Never>?
        private var startup: Task<Void, Never>?
        #if DEBUG
            var interruptBeforeFinish: ((UInt64) -> Void)?
            var afterIsolatedDrain: (() -> Void)?
            private(set) var finishedIDs = [UInt64]()

            // A fresh SKTestSession history can reuse both the ID and purchase date.
            private static var observers: [Task<Void, Never>]?
            private static var operations: [Task<Void, Never>]?

            static func resetTestHistory() {
                finishes.removeAll()
                observers = []
                operations = []
            }

            // XCTest resets the one process-wide storefront between cases.
            // Join all consumers before it clears that history. This never
            // edits the catalog or acknowledges a transaction from the test.
            static func closeTestHistory() async {
                for operation in operations ?? [] { await operation.value }
                let pending = observers ?? []
                for observer in pending { observer.cancel() }
                for observer in pending { await observer.value }
                for task in finishes.values { await task.value }
                observers = nil
                operations = nil
            }
        #endif
        private var checkout: Task<Product.PurchaseResult, Error>?
        private var product: Product?
        private var activeReceipt: UInt64?
        private var revoked = Set<UInt64>()
        private let purchase: (Product) async throws -> Product.PurchaseResult
        private let synchronize: () async throws -> Void
        private(set) var entitlement: Entitlement
        private(set) var busy = false
        var change: (() -> Void)?
        var message: ((String) -> Void)?
        var price: String? { product?.displayPrice }

        init(
            arguments: [String] = ProcessInfo.processInfo.arguments,
            purchase: @escaping (Product) async throws -> Product.PurchaseResult = {
                try await $0.purchase()
            },
            synchronize: @escaping () async throws -> Void = { try await AppStore.sync() }
        ) {
            self.purchase = purchase
            self.synchronize = synchronize
            #if DEBUG
                entitlement = arguments.contains("-store") ? .free : .preview
            #else
                entitlement = .free
            #endif
        }

        func start() {
            guard entitlement.showsStore, startup == nil else { return }
            observeUpdates()
            startup = Task {
                for await result in Transaction.unfinished { await settle(result) }
                #if DEBUG
                    if let afterIsolatedDrain {
                        afterIsolatedDrain()
                        return
                    }
                #endif
                _ = await refresh()
                if !entitlement.grantsAccess { _ = try? await loadProduct() }
            }
            #if DEBUG
                if let startup { Self.operations?.append(startup) }
            #endif
        }

        private func observeUpdates() {
            guard listener == nil else { return }
            #if DEBUG
                if afterIsolatedDrain != nil || interruptBeforeFinish != nil { return }
            #endif
            listener = Task { [weak self] in
                for await event in Transaction.updates {
                    guard let self, !Task.isCancelled else { break }
                    guard await self.published(event) else { continue }
                    await self.settle(event)
                }
            }
            #if DEBUG
                if let listener { Self.observers?.append(listener) }
            #endif
        }

        deinit { listener?.cancel() }

        /// Every source applies its own verified state, including revocations.
        /// Publish the task on the main actor before suspension so an overlapping
        /// update, checkout or restore joins the same acknowledgement.
        private func settle(_ result: VerificationResult<Transaction>, sale: Bool = false) async {
            guard case .verified(let receipt) = result, receipt.productID == Self.productID,
                receipt.productType == .nonConsumable
            else { return }
            apply(receipt)
            #if DEBUG
                if let interruptBeforeFinish {
                    interruptBeforeFinish(receipt.id)
                    return
                }
            #endif
            let key = PurchaseKey(id: receipt.id, purchased: receipt.purchaseDate)
            if let existing = Self.finishes[key] {
                await existing.value
                return
            }
            // An entitlement can already be finished. A queue miss must never
            // reserve its key or acknowledge an update that precedes approval.
            let item = await Self.queued(key, sale: sale)
            // A second scene or update may have acquired the key during the scan.
            if let existing = Self.finishes[key] {
                await existing.value
                return
            }
            guard let receipt = item else { return }
            // The updates stream can own this key before purchase() returns.
            // Join that exact checkout without ever issuing a second purchase.
            let inFlight = checkout
            let owner = Task {
                func acknowledge(_ receipt: Transaction) async { await receipt.finish() }
                await acknowledge(receipt)
                guard receipt.revocationDate == nil else { return }
                if !sale {
                    guard let inFlight, case .success(.verified(let paid)) = try? await inFlight.value,
                        key.matches(paid), paid.revocationDate == nil
                    else { return }
                }
                // A returned finish is not proof of queue removal. Reconcile
                // only a continuously outstanding, verified direct purchase.
                // One missing, replaced or revoked receipt ends the check.
                var latest = receipt
                for delay in Self.publicationDelays {
                    if delay > 0 { try? await Task.sleep(nanoseconds: delay * 1_000_000) }
                    guard !Task.isCancelled, let pending = await Self.queued(key),
                        pending.revocationDate == nil
                    else { return }
                    latest = pending
                }
                #if DEBUG
                    if Self.operations != nil {
                        print(
                            "Outstanding after finish", latest.id, latest.purchaseDate.timeIntervalSince1970)
                    }
                #endif
                await acknowledge(latest)
                #if DEBUG
                    if Self.operations != nil {
                        let pending = await Self.queued(key)
                        print("Queue after reconciliation", key.id, pending == nil ? "clear" : "outstanding")
                    }
                #endif
            }
            Self.finishes[key] = owner
            await owner.value
            #if DEBUG
                finishedIDs.append(receipt.id)
                if Self.operations != nil {
                    print("Settlement owner", receipt.id, receipt.purchaseDate.timeIntervalSince1970)
                }
            #endif
        }

        /// A delayed read must not resurrect a refunded receipt or remove a newer purchase.
        private func apply(_ receipt: Transaction) {
            guard receipt.productID == Self.productID, receipt.productType == .nonConsumable else { return }
            let before = entitlement
            if receipt.revocationDate != nil {
                revoked.insert(receipt.id)
                guard activeReceipt == receipt.id else { return }
                activeReceipt = nil
                entitlement = entitlement.applying(.revoked)
            } else {
                guard !revoked.contains(receipt.id) else { return }
                activeReceipt = receipt.id
                entitlement = entitlement.applying(.verified)
            }
            if before != entitlement { change?() }
        }

        private static var publicationDelays: [UInt64] { [0, 16, 32, 64, 128, 256, 512] }

        private static func queued(_ key: PurchaseKey, sale: Bool = false) async -> Transaction? {
            // A successful same-device purchase need not also arrive on updates.
            // Allow publication of that sale without delaying ordinary restores.
            for delay in publicationDelays {
                if delay > 0 {
                    guard sale, finishes[key] == nil else { break }
                    try? await Task.sleep(nanoseconds: delay * 1_000_000)
                }
                guard !Task.isCancelled else { return nil }
                for await item in Transaction.unfinished {
                    if case .verified(let transaction) = item, key.matches(transaction) { return transaction }
                }
            }
            return nil
        }

        // During Ask to Buy an update can arrive before the purchase is
        // approved. Only the verified owner and the matching published queue
        // item can authorize that delivery. Revocations must relock immediately.
        private func published(_ event: VerificationResult<Transaction>) async -> Bool {
            guard case .verified(let receipt) = event, receipt.productID == Self.productID,
                receipt.productType == .nonConsumable
            else { return false }
            if receipt.revocationDate != nil { return true }
            let key = PurchaseKey(id: receipt.id, purchased: receipt.purchaseDate)
            // Local StoreKit views need not publish in the same actor turn.
            // Probe immediately, allow bounded propagation, then leave a
            // pending request for the actual approval update.
            for delay in Self.publicationDelays {
                if delay > 0 { try? await Task.sleep(nanoseconds: delay * 1_000_000) }
                guard !Task.isCancelled else { return false }
                for await item in Transaction.currentEntitlements {
                    guard case .verified(let current) = item, current.revocationDate == nil,
                        key.matches(current)
                    else { continue }
                    if Self.finishes[key] != nil { return true }
                    if await Self.queued(key) != nil { return true }
                }
            }
            return false
        }

        /// An empty or unverifiable scan cannot revoke a previously verified purchase.
        private func refresh() async -> Bool {
            var observed = false
            for await result in Transaction.currentEntitlements {
                switch result {
                case .verified(let transaction):
                    guard transaction.productID == Self.productID else { continue }
                    observed = true
                    await settle(result)
                case .unverified(let transaction, _):
                    guard transaction.productID == Self.productID else { continue }
                    entitlement = entitlement.applying(.unverified)
                    return false
                }
            }
            if !observed { entitlement = entitlement.applying(.empty) }
            return true
        }

        private func loadProduct() async throws -> Product {
            if let product { return product }
            guard let offered = try await Product.products(for: [Self.productID]).first,
                offered.id == Self.productID, offered.type == .nonConsumable
            else { throw StoreError.missing }
            if product == nil {
                product = offered
                change?()
            }
            return offered
        }

        private enum StoreError: Error { case missing, unverified }
        func request(restore: Bool) {
            guard entitlement.showsStore, !busy else { return }
            busy = true
            if !restore { observeUpdates() }
            let operation = Task {
                // Keep the updates stream live, but finish reading the initial
                // receipt before checkout can create a pending purchase.
                await startup?.value
                defer {
                    busy = false
                    if entitlement.grantsAccess { change?() }
                }
                do {
                    if restore {
                        try await synchronize()
                        guard await refresh() else { throw StoreError.unverified }
                        message?(
                            entitlement.grantsAccess
                                ? "Your full journey is restored."
                                : "No full journey was found for this Apple Account.")
                        return
                    }
                    guard !entitlement.grantsAccess else { return }
                    guard await refresh() else { throw StoreError.unverified }
                    guard !entitlement.grantsAccess else { return }
                    let pass = try await loadProduct()
                    guard !entitlement.grantsAccess else { return }
                    let order = Task { try await purchase(pass) }
                    checkout = order
                    defer { checkout = nil }
                    switch try await order.value {
                    case .success(let result):
                        guard case .verified(let receipt) = result, receipt.productID == Self.productID,
                            receipt.productType == .nonConsumable
                        else { throw StoreError.unverified }
                        await settle(result, sale: true)
                        guard entitlement.grantsAccess else { throw StoreError.unverified }
                    case .pending: message?("Waiting for purchase approval.")
                    case .userCancelled: break
                    @unknown default: throw StoreError.unverified
                    }
                } catch StoreKitError.userCancelled {
                    return
                } catch {
                    message?(
                        "The App Store is unavailable or could not verify this pass. Your journey is saved. Try again later."
                    )
                }
            }
            #if DEBUG
                Self.operations?.append(operation)
            #else
                _ = operation
            #endif
        }
    }
#endif
