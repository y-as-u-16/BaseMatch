import CoreGraphics
import Testing

@testable import BaseMatch

@Suite("広告を出すかどうかの判断")
struct AdsConfigurationTests {
    private func unitID(_ value: Any?, arguments: [String] = [], tests: Bool = false) -> String? {
        AdsConfiguration.bannerUnitID(infoValue: value, arguments: arguments, isRunningTests: tests)
    }

    @Test("枠 ID があれば広告を出す")
    func showsAdsWithUnitID() {
        #expect(unitID("unit") == "unit")
    }

    @Test("枠 ID が無いか空なら広告を出さない")
    func hidesAdsWithoutUnitID() {
        #expect(unitID(nil) == nil)
        #expect(unitID("") == nil)
    }

    @Test("ユニットテストと UI テストでは広告を出さない")
    func hidesAdsInTests() {
        #expect(unitID("unit", tests: true) == nil)
        #expect(unitID("unit", arguments: ["-disableAds"]) == nil)
    }

    @Test("デモデータでは、指定したときだけ広告を出す")
    func showsAdsInDemoOnlyWhenAsked() {
        #expect(unitID("unit", arguments: ["-seedDemoData"]) == nil)
        #expect(unitID("unit", arguments: ["-seedDemoData", "-showAdsInDemo"]) == "unit")
    }
}

@Suite("広告の枠の開き方")
struct BannerAdStateTests {
    @Test("届くまでは場所を取らない")
    func closedUntilReceived() {
        #expect(BannerAdState().openHeight(reserving: nil) == 0)
    }

    @Test("届いたら広告の高さだけ開く")
    func opensToReceivedHeight() {
        #expect(BannerAdState().received(height: 80).openHeight(reserving: nil) == 80)
    }

    @Test("失敗したら閉じたままで、次に画面を開いたとき一度だけ読み直す")
    func retriesOnceAfterFailure() {
        let failed = BannerAdState().failed()
        #expect(failed.openHeight(reserving: nil) == 0)
        #expect(failed.needsRetry)
        #expect(!failed.retrying().needsRetry)
    }

    @Test("更新に失敗しても、出ている広告は残す")
    func keepsAdWhenRefreshFails() {
        let state = BannerAdState().received(height: 80).failed()
        #expect(state.openHeight(reserving: nil) == 80)
        #expect(!state.needsRetry)
    }

    @Test("場所を空けておく画面では、届く前から開いておく")
    func reservesSpaceBeforeReceived() {
        #expect(BannerAdState().openHeight(reserving: 50) == 50)
        #expect(BannerAdState().received(height: 40).openHeight(reserving: 50) == 50)
    }

    @Test("場所を空けておく画面でも、失敗したら空白を残さず、読み直しの間も閉じておく")
    func closesReservedSpaceAfterFailure() {
        let failed = BannerAdState().failed()
        #expect(failed.openHeight(reserving: 50) == 0)
        #expect(failed.retrying().openHeight(reserving: 50) == 0)
    }

    @Test("一度閉じた場所は、見ている最中には開かず、画面を開き直したときに開く")
    func reopensReservedSpaceOnReappear() {
        let late = BannerAdState().failed().retrying().received(height: 50)
        #expect(late.openHeight(reserving: 50) == 0)
        #expect(late.reappeared().openHeight(reserving: 50) == 50)
        #expect(BannerAdState().failed().reappeared().openHeight(reserving: 50) == 0)
    }
}
