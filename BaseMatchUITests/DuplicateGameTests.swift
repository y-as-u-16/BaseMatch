import XCTest

/// 作成ボタンを素早く2回押しても、試合が1つしかできないことを確かめる（#61）。
final class DuplicateGameTests: XCTestCase {
    func testDoubleTappingCreateMakesOnlyOneGame() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-seedDemoData", "-resetAppSettings", "-AppleLanguages", "(ja)"]
        app.launch()

        let recordTab = app.tabBars.buttons.element(boundBy: 1)
        XCTAssertTrue(recordTab.waitForExistence(timeout: 15))
        recordTab.tap()
        app.buttons["試合を追加"].firstMatch.tap()

        let opponent = app.textFields.firstMatch
        XCTAssertTrue(opponent.waitForExistence(timeout: 10), "作成画面が開かない")
        opponent.tap()
        opponent.typeText("Reds")
        app.buttons["作成する"].firstMatch.doubleTap()

        let addPlateAppearance = app.descendants(matching: .any)
            .matching(identifier: "addPlateAppearance").firstMatch
        XCTAssertTrue(addPlateAppearance.waitForExistence(timeout: 10), "作成後に試合詳細へ進まない")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        XCTAssertTrue(app.buttons["試合を追加"].firstMatch.waitForExistence(timeout: 5))
        let created = app.buttons.matching(identifier: "gameCard")
            .matching(NSPredicate(format: "label CONTAINS %@", "Reds"))
        XCTAssertTrue(created.firstMatch.waitForExistence(timeout: 5), "作った試合が一覧に無い")
        XCTAssertEqual(created.count, 1, "同じ試合が複数できている")
    }
}
