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
        private var listener: Task<Void, Never>?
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
            guard entitlement.showsStore, listener == nil else { return }
            listener = Task { [weak self] in
                for await event in Transaction.updates {
                    guard let self else { break }
                    if case .verified(let receipt) = event, receipt.productID == Self.productID {
                        self.apply(receipt)
                        await receipt.finish()
                    }
                }
            }
            Task {
                _ = await refresh()
                if !entitlement.grantsAccess { _ = try? await loadProduct() }
            }
        }
        deinit { listener?.cancel() }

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

        /// An empty or unverifiable scan cannot revoke a previously verified purchase.
        private func refresh() async -> Bool {
            var observed = false
            for await result in Transaction.currentEntitlements {
                switch result {
                case .verified(let transaction):
                    guard transaction.productID == Self.productID else { continue }
                    observed = true
                    apply(transaction)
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
            Task {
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
                    switch try await purchase(pass) {
                    case .success(.verified(let receipt)):
                        apply(receipt)
                        guard entitlement.grantsAccess else { throw StoreError.unverified }
                        await receipt.finish()
                    case .success(.unverified): throw StoreError.unverified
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
        }
    }
#endif
