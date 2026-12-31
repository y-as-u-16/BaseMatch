import Foundation
import Observation
import OSLog

/// 広告オフに登録しているかどうか。正しい値は StoreKit にあり、端末に覚えた値は起動直後のつなぎにだけ使う。
@MainActor
@Observable
final class AdFreeStore {
    enum Status: Equatable {
        /// まだ確かめていない。登録済みの人に広告を一瞬見せないよう、広告ありとは区別する。
        case unknown
        case subscribed
        case notSubscribed
    }

    enum Activity { case purchasing, restoring }

    private(set) var status: Status
    private(set) var offerState = AdFreeOfferState.loading
    private(set) var activity: Activity?

    @ObservationIgnored private let client: AdFreeStoreClient
    @ObservationIgnored private let defaults: UserDefaults
    /// 確認の間に購入が成立したら、古い答えで上書きしないための番号。
    @ObservationIgnored private var revision = 0
    private static let subscribedKey = "adFreeSubscription.isActive"
    private static let logger = Logger(subsystem: "com.basematch.app", category: "Purchases")

    init(client: AdFreeStoreClient, defaults: UserDefaults = .standard) {
        self.client = client
        self.defaults = defaults
        status = defaults.bool(forKey: Self.subscribedKey) ? .subscribed : .unknown
    }

    var isAdFree: Bool { status == .subscribed }
    var allowsAds: Bool { status == .notSubscribed }
    var isBusy: Bool { activity != nil }

    var offer: AdFreeOffer? {
        guard case .available(let offer) = offerState else { return nil }
        return offer
    }

    func refresh() async {
        revision += 1
        let startedRevision = revision
        let isEntitled = await client.isEntitled()
        // 取り消された読み取りは、途中で終わって「登録なし」に見える。
        guard startedRevision == revision, !Task.isCancelled else { return }
        apply(isEntitled: isEntitled)
    }

    /// 更新・返金・承認待ちの成立・別の端末での購入を受け取る。取り消されるまで終わらない。
    func observeUpdates() async {
        for await _ in client.entitlementUpdates() {
            await refresh()
        }
    }

    func loadOffer() async {
        do {
            if let offer = try await client.loadOffer() {
                offerState = .available(offer)
                return
            }
        } catch {
            Self.logger.notice("Loading the product failed: \(error.localizedDescription, privacy: .public)")
        }
        if offer == nil { offerState = .unavailable }
    }

    func retryLoadingOffer() async {
        offerState = .loading
        await loadOffer()
    }

    func purchase(using perform: AdFreeStoreClient.PurchaseHandler) async -> AdFreePurchaseOutcome {
        guard !isBusy else { return .cancelled }
        activity = .purchasing
        defer { activity = nil }
        do {
            let outcome = try await client.purchase(perform)
            if outcome == .purchased { apply(isEntitled: true) }
            return outcome
        } catch {
            Self.logger.error("Purchase failed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    func restore() async -> AdFreeRestoreOutcome {
        guard !isBusy else { return .cancelled }
        activity = .restoring
        defer { activity = nil }
        do {
            try await client.syncPurchases()
        } catch is CancellationError {
            return .cancelled
        } catch {
            Self.logger.error("Restore failed: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
        let startedRevision = revision
        let isEntitled = await client.isEntitled()
        // 待つ間に別の確認が始まっていたら、「登録なし」は古い答えかもしれないので使わない。
        if isEntitled || startedRevision == revision { apply(isEntitled: isEntitled) }
        return isAdFree ? .restored : .nothingToRestore
    }

    private func apply(isEntitled: Bool) {
        revision += 1
        status = isEntitled ? .subscribed : .notSubscribed
        defaults.set(isEntitled, forKey: Self.subscribedKey)
    }
}
