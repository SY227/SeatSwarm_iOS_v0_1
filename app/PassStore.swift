import Foundation

#if SEAT_ARCADE
    /// Arcade editions have no entitlement checks, purchase UI or StoreKit dependency.
    @MainActor
    final class PassStore {
        var change: (() -> Void)?
        var message: ((String) -> Void)?
        let preview = true
        let full = true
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
        private(set) var unlocked = false
        private var product: Product?
        private var busy = false
        var change: (() -> Void)?
        var message: ((String) -> Void)?
        var price: String? { product?.displayPrice }
        var preview: Bool {
            #if DEBUG
                return !ProcessInfo.processInfo.arguments.contains("-store")
            #else
                return false
            #endif
        }
        var full: Bool { unlocked || preview }
        func start() {
            guard !preview else { return }
            listener = Task { [weak self] in
                for await event in Transaction.updates {
                    guard let self else { break }
                    if case .verified(let transaction) = event, transaction.productID == Self.productID {
                        await self.refresh()
                        await transaction.finish()
                    }
                }
            }
            Task {
                await refresh()
                _ = try? await loadProduct()
            }
        }
        deinit { listener?.cancel() }

        private func refresh() async {
            var hasPass = false
            for await result in Transaction.currentEntitlements {
                if case .verified(let transaction) = result, transaction.productID == Self.productID,
                    transaction.revocationDate == nil
                {
                    hasPass = true
                }
            }
            let changed = unlocked != hasPass
            unlocked = hasPass
            if changed { change?() }
        }
        private func loadProduct() async throws -> Product {
            if let product { return product }
            guard let offered = try await Product.products(for: [Self.productID]).first,
                offered.type == .nonConsumable
            else { throw StoreError.missing }
            product = offered
            return offered
        }
        private enum StoreError: Error { case missing, unverified }
        func request(restore: Bool) {
            guard !busy else { return }
            busy = true
            Task {
                defer { busy = false }
                do {
                    if restore {
                        try await AppStore.sync()
                        await refresh()
                        message?(
                            unlocked
                                ? "Your full journey is restored."
                                : "No full journey was found for this Apple Account.")
                        return
                    }
                    let pass = try await loadProduct()
                    switch try await pass.purchase() {
                    case .success(.verified(let receipt)):
                        guard receipt.productID == Self.productID, receipt.revocationDate == nil else {
                            throw StoreError.unverified
                        }
                        await refresh()
                        await receipt.finish()
                    case .success(.unverified): throw StoreError.unverified
                    case .pending: message?("Waiting for purchase approval.")
                    case .userCancelled: break
                    @unknown default: throw StoreError.unverified
                    }
                } catch {
                    message?(
                        "The App Store is unavailable or could not verify this pass. Your journey is saved. Try again later."
                    )
                }
            }
        }
    }
#endif
