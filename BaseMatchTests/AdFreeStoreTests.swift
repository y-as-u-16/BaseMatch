import Foundation
import Testing

@testable import BaseMatch

@MainActor
@Suite("広告オフの登録の状態")
struct AdFreeStoreTests {
    private struct Offline: Error {}

    @MainActor
    private final class FakeAppStore {
        var isEntitled = false
        var offer: AdFreeOffer? = AdFreeOffer(name: "Ad-Free", displayPrice: "¥250")
        var offerError: (any Error)?
        var purchaseResult: Result<AdFreePurchaseOutcome, any Error> = .success(.purchased)
        var restoreError: (any Error)?
        var onReadEntitlement: @MainActor () async -> Void = {}
        var onPurchase: @MainActor () async -> Void = {}
        var onSync: @MainActor () async -> Void = {}
        var purchaseCount = 0
        var restoreCount = 0
        let updates = AsyncStream<Void>.makeStream()

        var client: AdFreeStoreClient {
            AdFreeStoreClient(
                isEntitled: {
                    let answer = self.isEntitled
                    await self.onReadEntitlement()
                    return answer
                },
                entitlementUpdates: { self.updates.stream },
                loadOffer: {
                    if let error = self.offerError { throw error }
                    return self.offer
                },
                purchase: { _ in
                    self.purchaseCount += 1
                    await self.onPurchase()
                    return try self.purchaseResult.get()
                },
                syncPurchases: {
                    self.restoreCount += 1
                    await self.onSync()
                    if let error = self.restoreError { throw error }
                }
            )
        }
    }

    private let appStore = FakeAppStore()
    private let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: "AdFreeStoreTests-\(UUID().uuidString)")!
    }

    private func makeStore() -> AdFreeStore {
        AdFreeStore(client: appStore.client, defaults: defaults)
    }

    private func purchase(_ store: AdFreeStore) async -> AdFreePurchaseOutcome {
        await store.purchase(using: { _ in throw Offline() })
    }

    // MARK: - 起動

    @Test("初めての起動では確かめ終わるまで広告を出してよいと言わない")
    func staysUnknownUntilChecked() async {
        let store = makeStore()
        #expect(store.status == .unknown)
        #expect(!store.allowsAds)
        #expect(!store.isAdFree)

        await store.refresh()
        #expect(store.status == .notSubscribed)
        #expect(store.allowsAds)
    }

    @Test("登録中と分かれば次の起動は最初から広告なしで始まる")
    func remembersSubscription() async {
        appStore.isEntitled = true
        await makeStore().refresh()

        #expect(makeStore().status == .subscribed)
    }

    @Test("覚えていた登録が切れていたら広告ありに戻し次の起動にも残さない")
    func forgetsExpiredSubscription() async {
        appStore.isEntitled = true
        await makeStore().refresh()

        appStore.isEntitled = false
        let store = makeStore()
        #expect(store.isAdFree)
        await store.refresh()

        #expect(store.status == .notSubscribed)
        #expect(!makeStore().isAdFree)
    }

    @Test("承認や更新や返金が届いたら読み直す")
    func rereadsOnUpdates() async {
        let store = makeStore()
        let observation = Task { await store.observeUpdates() }
        defer { observation.cancel() }

        appStore.isEntitled = true
        appStore.updates.continuation.yield()
        await waitUntil { store.status == .subscribed }
        #expect(store.status == .subscribed)

        appStore.isEntitled = false
        appStore.updates.continuation.yield()
        await waitUntil { store.status == .notSubscribed }
        #expect(store.status == .notSubscribed)
    }

    @Test("重なった確認は後から始めた答えを使う")
    func usesLatestOfOverlappingRefreshes() async {
        let store = makeStore()
        appStore.onReadEntitlement = { [appStore] in
            appStore.onReadEntitlement = {}
            appStore.isEntitled = true
            await store.refresh()
        }
        await store.refresh()

        #expect(store.status == .subscribed)
        #expect(makeStore().isAdFree)
    }

    @Test("取り消された確認の答えは使わない")
    func ignoresCancelledRefresh() async {
        appStore.isEntitled = true
        await makeStore().refresh()
        appStore.isEntitled = false
        let store = makeStore()
        appStore.onReadEntitlement = { withUnsafeCurrentTask { $0?.cancel() } }
        await Task { await store.refresh() }.value

        #expect(store.status == .subscribed)
        #expect(makeStore().isAdFree)
    }

    // MARK: - 商品情報

    @Test("価格はStoreKitの表示用の文字をそのまま持つ")
    func keepsDisplayPrice() async {
        let store = makeStore()
        #expect(store.offerState == .loading)

        await store.loadOffer()
        #expect(store.offerState == .available(AdFreeOffer(name: "Ad-Free", displayPrice: "¥250")))
    }

    @Test("商品が無いときと取得に失敗したときは取れないと示しやり直せる")
    func retriesUnavailableOffer() async {
        appStore.offer = nil
        let store = makeStore()
        await store.loadOffer()
        #expect(store.offerState == .unavailable)

        appStore.offerError = Offline()
        await store.loadOffer()
        #expect(store.offerState == .unavailable)

        appStore.offerError = nil
        appStore.offer = AdFreeOffer(name: "Ad-Free", displayPrice: "$1.99")
        await store.retryLoadingOffer()
        #expect(store.offer?.displayPrice == "$1.99")
    }

    @Test("一度取れた価格は読み直しに失敗しても消さない")
    func keepsLoadedOfferOnFailure() async {
        let store = makeStore()
        await store.loadOffer()
        appStore.offerError = Offline()
        await store.loadOffer()

        #expect(store.offer?.displayPrice == "¥250")
    }

    // MARK: - 購入

    @Test("購入するとすぐ広告なしになり次の起動でも続く")
    func turnsOffAdsAfterPurchase() async {
        let store = makeStore()
        await store.refresh()

        #expect(await purchase(store) == .purchased)
        #expect(store.status == .subscribed)
        #expect(!store.isBusy)
        #expect(makeStore().isAdFree)
    }

    @Test("購入が成立しなければ広告はそのまま", arguments: [AdFreePurchaseOutcome.cancelled, .pending, .notAllowed, .failed])
    func keepsAdsWithoutPurchase(outcome: AdFreePurchaseOutcome) async {
        appStore.purchaseResult = .success(outcome)
        let store = makeStore()
        await store.refresh()

        #expect(await purchase(store) == outcome)
        #expect(store.status == .notSubscribed)
        #expect(!store.isBusy)
        #expect(!makeStore().isAdFree)
    }

    @Test("購入でエラーが起きたら失敗として返し次はやり直せる")
    func retriesFailedPurchase() async {
        appStore.purchaseResult = .failure(Offline())
        let store = makeStore()
        #expect(await purchase(store) == .failed)

        appStore.purchaseResult = .success(.purchased)
        #expect(await purchase(store) == .purchased)
    }

    @Test("購入の途中でもう一度押しても二重に買わない")
    func preventsDoublePurchase() async {
        let store = makeStore()
        var second: AdFreePurchaseOutcome?
        appStore.onPurchase = { [appStore] in
            appStore.onPurchase = {}
            #expect(store.isBusy)
            second = await store.purchase(using: { _ in throw Offline() })
        }

        #expect(await purchase(store) == .purchased)
        #expect(second == .cancelled)
        #expect(appStore.purchaseCount == 1)
    }

    @Test("購入の前に始めた確認が後から終わっても登録中のまま")
    func keepsPurchaseOverEarlierRefresh() async {
        let store = makeStore()
        appStore.onReadEntitlement = { [appStore] in
            appStore.onReadEntitlement = {}
            _ = await store.purchase(using: { _ in throw Offline() })
        }
        await store.refresh()

        #expect(store.status == .subscribed)
        #expect(makeStore().isAdFree)
    }

    // MARK: - 復元

    @Test("復元で登録が見つかれば広告なしになる")
    func restoresSubscription() async {
        appStore.isEntitled = true
        let store = makeStore()

        #expect(await store.restore() == .restored)
        #expect(store.isAdFree)
        #expect(appStore.restoreCount == 1)
    }

    @Test("復元するものが無ければそう伝える")
    func reportsNothingToRestore() async {
        let store = makeStore()
        #expect(await store.restore() == .nothingToRestore)
        #expect(store.status == .notSubscribed)
    }

    @Test("復元の確認の間に登録が成立したら古い答えで上書きしない")
    func keepsSubscriptionFoundDuringRestore() async {
        let store = makeStore()
        appStore.onReadEntitlement = { [appStore] in
            appStore.onReadEntitlement = {}
            appStore.isEntitled = true
            await store.refresh()
        }

        #expect(await store.restore() == .restored)
        #expect(makeStore().isAdFree)
    }

    @Test("購入の途中では復元を始めない")
    func blocksRestoreDuringPurchase() async {
        let store = makeStore()
        var restored: AdFreeRestoreOutcome?
        appStore.onPurchase = {
            #expect(store.activity == .purchasing)
            restored = await store.restore()
        }

        #expect(await purchase(store) == .purchased)
        #expect(restored == .cancelled)
        #expect(appStore.restoreCount == 0)
    }

    @Test("復元の途中では、もう一度の復元も購入も始めない")
    func blocksOthersDuringRestore() async {
        let store = makeStore()
        var restored: AdFreeRestoreOutcome?
        var purchased: AdFreePurchaseOutcome?
        appStore.onSync = { [appStore] in
            appStore.onSync = {}
            #expect(store.activity == .restoring)
            restored = await store.restore()
            purchased = await store.purchase(using: { _ in throw Offline() })
        }

        #expect(await store.restore() == .nothingToRestore)
        #expect(restored == .cancelled)
        #expect(purchased == .cancelled)
        #expect(appStore.restoreCount == 1)
        #expect(appStore.purchaseCount == 0)
        #expect(!store.isBusy)
    }

    @Test("復元のサインインをやめたときと失敗したときを分ける")
    func separatesCancelledAndFailedRestore() async {
        let store = makeStore()
        appStore.restoreError = CancellationError()
        #expect(await store.restore() == .cancelled)

        appStore.restoreError = Offline()
        #expect(await store.restore() == .failed)
        #expect(!store.isBusy)
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}

@MainActor
@Suite("購入と復元の結果の知らせ")
struct AdFreeNoticeTests {
    @Test("成立したときとやめたときは何も出さない")
    func staysSilentOnSuccessAndCancel() {
        #expect(AdFreePurchaseOutcome.purchased.notice == nil)
        #expect(AdFreePurchaseOutcome.cancelled.notice == nil)
        #expect(AdFreeRestoreOutcome.cancelled.notice == nil)
    }

    @Test("成立しなかった購入は理由を知らせる", arguments: [AdFreePurchaseOutcome.pending, .notAllowed, .failed])
    func explainsUnfinishedPurchase(outcome: AdFreePurchaseOutcome) {
        #expect(outcome.notice != nil)
    }

    @Test("復元の結果を知らせる", arguments: [AdFreeRestoreOutcome.restored, .nothingToRestore, .failed])
    func explainsRestoreResult(outcome: AdFreeRestoreOutcome) {
        #expect(outcome.notice != nil)
    }
}
