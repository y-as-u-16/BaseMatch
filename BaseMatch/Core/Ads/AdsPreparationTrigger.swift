/// 広告の準備を始めるきっかけ。値が変わるたびに、始めてよいかを見直す。
struct AdsPreparationTrigger: Equatable {
    let isActive: Bool
    let hasRecordedGame: Bool
    let isAtHome: Bool
    /// 広告オフに登録していないと確かめ終わったか。登録中の人には、同意も追跡も聞かない。
    let allowsAds: Bool

    /// 何のアプリか分かる前に追跡の確認を出すと断られやすいため、最初の試合を記録してホームに戻るまで待つ。
    var isReady: Bool { isActive && hasRecordedGame && isAtHome && allowsAds }
}
