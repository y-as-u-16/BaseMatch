import Foundation

/// 広告オフの月額サブスクリプション（#66）。
nonisolated enum AdFreeSubscription {
    /// App Store Connect に登録すると変えられない。
    static let productID = "basematch.pro.monthly"
    /// Apple の標準の使用許諾契約。独自の利用規約は作らない。
    static let termsOfUseURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
}

/// 購入画面に出す商品の情報。通貨も書式も国によって違うため、価格は StoreKit の表示用の文字のまま持つ。
nonisolated struct AdFreeOffer: Equatable, Sendable {
    let name: String
    let displayPrice: String
}

nonisolated enum AdFreeOfferState: Equatable {
    case loading
    case available(AdFreeOffer)
    case unavailable
}

nonisolated enum AdFreePurchaseOutcome: Equatable, Sendable {
    case purchased
    case cancelled
    /// 保護者の承認待ちなど。承認されると、あとから更新として届く。
    case pending
    /// スクリーンタイムなどで、この端末での購入が止められている。
    case notAllowed
    case failed
}

nonisolated enum AdFreeRestoreOutcome: Equatable, Sendable {
    case restored
    case nothingToRestore
    case cancelled
    case failed
}
