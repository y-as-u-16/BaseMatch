/// 広告を出すかどうかの切り替えはここだけに置く。nil なら、確認も広告も余白も出ない。
enum AdsConfiguration {
    static let bannerUnitIDKey = "BaseMatchAdMobBannerUnitID"

    static func bannerUnitID(infoValue: Any?, arguments: [String], isRunningTests: Bool) -> String? {
        guard !isRunningTests, !arguments.contains("-disableAds") else { return nil }
        // デモデータはストア画像の撮影に使うため、既定では広告を出さない。
        guard !arguments.contains("-seedDemoData") || arguments.contains("-showAdsInDemo") else { return nil }
        guard let unitID = infoValue as? String, !unitID.isEmpty else { return nil }
        return unitID
    }
}
