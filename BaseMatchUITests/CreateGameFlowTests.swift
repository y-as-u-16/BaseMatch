import XCTest

/// 試合を作ったあと、そのまま打席を入れられる画面へ進むことを確かめる（#60）。
final class CreateGameFlowTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launchArguments = ["-seedDemoData", "-resetAppSettings", "-AppleLanguages", "(ja)"]
        app.launch()
    }

    func testCreatingGameOpensItsDetailAndBackReturnsToCalendar() throws {
        let recordTab = app.tabBars.buttons.element(boundBy: 1)
        XCTAssertTrue(recordTab.waitForExistence(timeout: 15))
        recordTab.tap()
        app.buttons["試合を追加"].firstMatch.tap()

        let opponent = app.textFields.firstMatch
        XCTAssertTrue(opponent.waitForExistence(timeout: 10), "作成画面が開かない")
        opponent.tap()
        opponent.typeText("Reds")
        app.buttons["作成する"].firstMatch.tap()

        let addPlateAppearance = app.descendants(matching: .any)
            .matching(identifier: "addPlateAppearance").firstMatch
        XCTAssertTrue(addPlateAppearance.waitForExistence(timeout: 10), "作成後に試合詳細へ進まない")
        XCTAssertTrue(app.staticTexts["Reds"].firstMatch.exists, "作った試合の詳細ではない")
        XCTAssertTrue(app.staticTexts["試合中"].exists, "得点の無い試合が試合中と出ない")

        app.navigationBars.buttons.element(boundBy: 0).tap()

        XCTAssertTrue(app.buttons["試合を追加"].firstMatch.waitForExistence(timeout: 5), "戻ると記録の画面に戻らない")
        XCTAssertFalse(app.buttons["作成する"].exists, "戻ると作成画面が残っている")
    }
}
