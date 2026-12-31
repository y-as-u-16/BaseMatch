import StoreKitTest
import XCTest

/// 広告オフの購入を、偽の App Store につないで画面から確かめる（docs/PURCHASES.md）。
final class AdFreeSubscriptionTests: XCTestCase {
    private var app: XCUIApplication!
    private var session: SKTestSession!

    override func setUp() async throws {
        continueAfterFailure = false
        guard #available(iOS 27.0, *) else {
            throw XCTSkip("iOS 27 より前のシミュレータでは偽の App Store が動かない")
        }
        // 設定ファイルは単体テストの側にだけ入れているので、置き場所から直接読む。
        let file = URL(filePath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "BaseMatchTests/StoreKit/BaseMatch.storekit")
        session = try SKTestSession(contentsOf: file)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        try await Task.sleep(for: .seconds(1))
        await launch()
    }

    override func tearDown() async throws {
        session?.clearTransactions()
    }

    @MainActor
    func testPurchaseSwitchesSettingsAndSurvivesRelaunch() throws {
        buyFromSettings()

        launch()
        openSettings()
        XCTAssertTrue(app.buttons["manageAdFree"].waitForExistence(timeout: 5), "起動し直すと登録が消える")
    }

    @MainActor
    func testExpiredSubscriptionIsNoticedOnReturnAndOnLaunch() throws {
        buyFromSettings()
        XCUIDevice.shared.press(.home)
        session.clearTransactions()
        sleep(2)
        app.activate()
        XCTAssertTrue(app.buttons["removeAds"].waitForExistence(timeout: 10), "前面に戻っても登録中のまま")

        buyFromSettings()
        app.terminate()
        session.clearTransactions()
        sleep(2)
        launch()
        openSettings()
        XCTAssertTrue(app.buttons["removeAds"].waitForExistence(timeout: 10), "起動し直しても登録中のまま")
    }

    @MainActor
    func testRestoreTellsNothingWasFound() throws {
        openSettings()
        app.buttons["restorePurchases"].tap()
        XCTAssertTrue(app.alerts["復元できる購入がありません"].waitForExistence(timeout: 15), "結果の知らせが出ない")
    }

    @MainActor
    func testUnavailableProductCanBeRetried() async throws {
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        launch()
        openSettings()
        app.buttons["removeAds"].tap()
        let retry = app.buttons["retryAdFreeOffer"]
        XCTAssertTrue(retry.waitForExistence(timeout: 10), "取れないことを伝えていない")

        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        retry.tap()
        XCTAssertTrue(app.buttons["subscribeAdFree"].waitForExistence(timeout: 10), "やり直しても価格が出ない")
    }

    @MainActor
    private func buyFromSettings() {
        if !app.buttons["removeAds"].exists { openSettings() }
        app.buttons["removeAds"].tap()
        let subscribe = app.buttons["subscribeAdFree"]
        XCTAssertTrue(subscribe.waitForExistence(timeout: 10), "登録ボタンが無い")
        XCTAssertTrue(subscribe.label.contains("250"), "価格が出ていない: \(subscribe.label)")

        subscribe.tap()
        XCTAssertTrue(app.buttons["manageAdFree"].waitForExistence(timeout: 15), "登録中に変わらない")
        XCTAssertTrue(subscribe.waitForNonExistence(timeout: 5), "購入画面が閉じない")
    }

    @MainActor
    private func launch() {
        app = XCUIApplication()
        app.launchArguments = ["-seedDemoData", "-resetAppSettings"]
        app.launch()
    }

    @MainActor
    private func openSettings() {
        let gear = app.buttons["設定を開く"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: 10), "設定ボタンが無い")
        gear.tap()
        let restore = app.buttons["restorePurchases"]
        for _ in 0..<6 where !restore.isHittable { app.swipeUp() }
        XCTAssertTrue(restore.isHittable, "広告の区画が無い")
    }
}
