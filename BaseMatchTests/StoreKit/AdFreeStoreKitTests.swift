import Foundation
import StoreKit
import StoreKitTest
import Testing

@testable import BaseMatch

enum FakeAppStoreFile {
    private final class BundleToken {}

    static func url() throws -> URL {
        try #require(Bundle(for: BundleToken.self).url(forResource: "BaseMatch", withExtension: "storekit"))
    }

    /// iOS 26.5 のシミュレータでは、コマンドから動かすと設定が届かず、商品が1つも返らない（2026-12-31 に実測）。
    static var isUsable: Bool {
        if #available(iOS 27.0, *) { true } else { false }
    }
}

@Suite("偽の App Store の設定ファイル")
struct FakeAppStoreFileTests {
    @Test("偽のAppStoreの商品IDがアプリと同じ")
    func matchesProductID() throws {
        let text = try String(contentsOf: FakeAppStoreFile.url(), encoding: .utf8)
        #expect(text.contains("\"productID\" : \"\(AdFreeSubscription.productID)\""))
    }
}

/// Xcode の偽の App Store（BaseMatch.storekit）で、本物の StoreKit の呼び出しを確かめる。
/// 偽の App Store はテスト全体で1つなので、順番に動かす。
@MainActor
@Suite(
    "偽の App Store での購入",
    .serialized,
    .timeLimit(.minutes(1)),
    .enabled(if: FakeAppStoreFile.isUsable, "iOS 27 より前のシミュレータでは偽の App Store が動かない（docs/PURCHASES.md）")
)
struct AdFreeStoreKitTests {
    private let session: SKTestSession
    private let defaults = UserDefaults(suiteName: "AdFreeStoreKitTests-\(UUID().uuidString)")!

    init() async throws {
        session = try SKTestSession(contentsOf: FakeAppStoreFile.url())
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        try await waitForPreviousPurchaseToClear()
    }

    private func makeStore() -> AdFreeStore {
        AdFreeStore(client: .live, defaults: defaults)
    }

    private func purchase(_ store: AdFreeStore) async -> AdFreePurchaseOutcome {
        await store.purchase(using: { try await $0.purchase() })
    }

    @Test("商品IDと価格と更新の間隔が決めたとおり")
    func matchesDecidedProduct() async throws {
        let product = try #require(try await Product.products(for: [AdFreeSubscription.productID]).first)
        #expect(product.price == 250)
        #expect(product.subscription?.subscriptionPeriod == .monthly)
        #expect(product.subscription?.introductoryOffer == nil)
        #expect(!product.isFamilyShareable)

        let store = makeStore()
        await store.loadOffer()
        #expect(store.offer?.displayPrice == product.displayPrice)
    }

    @Test("購入すると広告なしになり期限が切れると戻る")
    func turnsOffAdsUntilExpiration() async throws {
        session.timeRate = .oneRenewalEveryTenSeconds
        let store = makeStore()
        await store.refresh()
        #expect(store.status == .notSubscribed)

        #expect(await purchase(store) == .purchased)
        await store.refresh()
        #expect(await unfinishedCount() == 0)
        #expect(store.status == .subscribed)

        try await letPurchaseSettle()
        let transaction = try #require(session.allTransactions().first)
        try session.disableAutoRenewForTransaction(identifier: transaction.identifier)
        try await Task.sleep(for: .seconds(11))
        await store.refresh()
        #expect(store.status == .notSubscribed)
    }

    @Test("自動で更新されても広告なしが続く")
    func staysAdFreeAcrossRenewal() async throws {
        session.timeRate = .oneRenewalEveryTenSeconds
        let store = makeStore()
        #expect(await purchase(store) == .purchased)
        #expect(session.allTransactions().count == 1)

        try await Task.sleep(for: .seconds(12))
        await store.refresh()
        #expect(session.allTransactions().count > 1)
        #expect(store.status == .subscribed)
    }

    @Test("返金されると監視から届いて広告ありに戻る")
    func returnsAdsAfterRefund() async throws {
        let store = makeStore()
        let observation = Task { await store.observeUpdates() }
        defer { observation.cancel() }
        #expect(await purchase(store) == .purchased)

        let transaction = try #require(session.allTransactions().first)
        try await letPurchaseSettle()
        try session.refundTransaction(identifier: transaction.identifier)
        await waitUntil { store.status == .notSubscribed }
        #expect(store.status == .notSubscribed)
    }

    @Test("承認待ちの購入は承認されてから広告なしになる")
    func waitsForApproval() async throws {
        session.askToBuyEnabled = true
        let store = makeStore()
        await store.refresh()
        let observation = Task { await store.observeUpdates() }
        defer { observation.cancel() }

        #expect(await purchase(store) == .pending)
        #expect(store.status == .notSubscribed)

        let transaction = try #require(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: transaction.identifier)
        await waitUntil { store.status == .subscribed }
        #expect(store.status == .subscribed)
        #expect(await unfinishedCount() == 0)
    }

    @Test("購入の失敗とキャンセルを分ける")
    func separatesFailedAndCancelledPurchase() async throws {
        let store = makeStore()
        #expect(await store.purchase(using: { _ in .userCancelled }) == .cancelled)
        #expect(await store.purchase(using: { _ in throw StoreKitError.userCancelled }) == .cancelled)
        #expect(await store.purchase(using: { _ in throw Product.PurchaseError.purchaseNotAllowed }) == .notAllowed)

        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        #expect(await purchase(store) == .failed)
        #expect(store.status == .unknown)

        try await session.setSimulatedError(nil, forAPI: .purchase)
        #expect(await purchase(store) == .purchased)
    }

    @Test("署名を確かめられない購入は認めない")
    func rejectsUnverifiedPurchase() async throws {
        try await session.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)
        let store = makeStore()
        #expect(await purchase(store) == .failed)
        await store.refresh()
        #expect(store.status == .notSubscribed)
    }

    @Test("商品情報を取れないときは取れないと示す")
    func showsUnavailableOffer() async throws {
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        let store = makeStore()
        await store.loadOffer()
        #expect(store.offerState == .unavailable)
    }

    @Test("別の端末で買った登録を復元できる")
    func restoresPurchaseFromAnotherDevice() async throws {
        let store = makeStore()
        #expect(await store.restore() == .nothingToRestore)

        try await session.buyProduct(identifier: AdFreeSubscription.productID)
        #expect(await store.restore() == .restored)
        #expect(store.isAdFree)
    }

    @Test("復元のサインインをやめたときと失敗したときを分ける")
    func separatesCancelledAndFailedRestore() async throws {
        let store = makeStore()
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .appStoreSync)
        #expect(await store.restore() == .cancelled)

        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .appStoreSync)
        #expect(await store.restore() == .failed)
    }

    /// 取引を消した直後は、前のテストの購入がまだ有効と返ることがある。
    private func waitForPreviousPurchaseToClear() async throws {
        for _ in 0..<100 {
            guard await AdFreeStoreClient.live.isEntitled() else { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        Issue.record("前のテストの購入が消えない")
    }

    /// 購入の直後（数ミリ秒後）に返金や解約を起こすと、偽の App Store の知らせが届かず、StoreKit が古い答えを返し続ける。
    private func letPurchaseSettle() async throws {
        try await Task.sleep(for: .seconds(1))
    }

    /// 終わらせていない取引は、起動のたびに届き直す。
    private func unfinishedCount() async -> Int {
        var count = 0
        for await _ in Transaction.unfinished { count += 1 }
        return count
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async {
        for _ in 0..<100 where !condition() {
            try? await Task.sleep(for: .milliseconds(100))
        }
    }
}
