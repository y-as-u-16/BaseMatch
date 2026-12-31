import OSLog
import StoreKit

/// StoreKit の呼び出し。状態と順番の決まりは `AdFreeStore` に置き、ここには持たせない。
struct AdFreeStoreClient {
    /// 購入の確認画面は、SwiftUI では `@Environment(\.purchase)` から出す決まりなので、画面から受け取る。
    typealias PurchaseHandler = @MainActor (Product) async throws -> Product.PurchaseResult

    var isEntitled: @MainActor () async -> Bool
    var entitlementUpdates: @MainActor () -> AsyncStream<Void>
    var loadOffer: @MainActor () async throws -> AdFreeOffer?
    var purchase: @MainActor (PurchaseHandler) async throws -> AdFreePurchaseOutcome
    /// 利用者がやめたときは `CancellationError` を投げる。
    var syncPurchases: @MainActor () async throws -> Void
}

extension AdFreeStoreClient {
    private static let logger = Logger(subsystem: "com.basematch.app", category: "Purchases")

    static let live = AdFreeStoreClient(
        isEntitled: readEntitlement,
        entitlementUpdates: observeTransactions,
        loadOffer: {
            try await loadProduct().map { AdFreeOffer(name: $0.displayName, displayPrice: $0.displayPrice) }
        },
        purchase: purchase,
        syncPurchases: {
            do {
                try await StoreKit.AppStore.sync()
            } catch StoreKitError.userCancelled {
                throw CancellationError()
            }
        }
    )

    /// 単体テストの土台として起動したとき用。本物の監視が、テストの取引を先に受け取ってしまうのを防ぐ。
    static let inactive = AdFreeStoreClient(
        isEntitled: { false },
        entitlementUpdates: { AsyncStream { $0.finish() } },
        loadOffer: { nil },
        purchase: { _ in .failed },
        syncPurchases: {}
    )

    @MainActor
    private static func loadProduct() async throws -> Product? {
        let product = try await Product.products(for: [AdFreeSubscription.productID]).first
        if product == nil { logger.error("Product not found: \(AdFreeSubscription.productID, privacy: .public)") }
        return product
    }

    /// 期限切れと返金済みは、StoreKit が除いて返す。
    /// https://developer.apple.com/documentation/storekit/transaction/currententitlements
    @MainActor
    private static func readEntitlement() async -> Bool {
        for await result in Transaction.currentEntitlements {
            guard let transaction = verified(result) else { continue }
            if transaction.productID == AdFreeSubscription.productID { return true }
        }
        return false
    }

    @MainActor
    private static func observeTransactions() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let task = Task {
                for await result in Transaction.updates {
                    guard let transaction = verified(result) else { continue }
                    await transaction.finish()
                    continuation.yield()
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    @MainActor
    private static func purchase(_ perform: PurchaseHandler) async throws -> AdFreePurchaseOutcome {
        guard StoreKit.AppStore.canMakePayments else { return .notAllowed }
        guard let product = try await loadProduct() else { return .failed }
        do {
            switch try await perform(product) {
            case .success(let result):
                guard let transaction = verified(result) else { return .failed }
                await transaction.finish()
                return .purchased
            case .userCancelled: return .cancelled
            case .pending: return .pending
            @unknown default: return .failed
            }
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch Product.PurchaseError.purchaseNotAllowed {
            return .notAllowed
        }
    }

    private static func verified(_ result: VerificationResult<Transaction>) -> Transaction? {
        switch result {
        case .verified(let transaction):
            return transaction
        case .unverified(_, let error):
            logger.error("Unverified transaction: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }
}
