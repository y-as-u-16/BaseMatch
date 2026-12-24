import XCTest

/// 標準カレンダーで離れた月へ飛べること、「今日」で戻れることを確認する。
final class MonthPickerTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        app.launchArguments = ["-seedDemoData", "-resetAppSettings", "-AppleLanguages", "(ja)"]
        app.launch()
        let recordTab = app.tabBars.buttons.element(boundBy: 1)
        XCTAssertTrue(recordTab.waitForExistence(timeout: 15))
        recordTab.tap()
        XCTAssertTrue(monthHeader.waitForExistence(timeout: 10), "年月の見出しが無い")
    }

    func testJumpToAnotherYearAndBackToToday() throws {
        let thisMonth = monthHeader.label
        let gamesToday = app.buttons.matching(identifier: "gameCard").count
        XCTAssertGreaterThan(gamesToday, 0, "デモの今日の試合が出ていない")

        app.buttons["DatePicker.Show"].firstMatch.tap()
        let yearWheel = app.pickerWheels.matching(
            NSPredicate(format: "value CONTAINS %@", "年")
        ).firstMatch
        XCTAssertTrue(yearWheel.waitForExistence(timeout: 5), "年のホイールが無い")
        yearWheel.adjust(toPickerWheelValue: "2024年")
        app.buttons["DatePicker.Hide"].firstMatch.tap()

        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "2024年"))
                .firstMatch.waitForExistence(timeout: 5),
            "選んだ年に移動していない"
        )
        XCTAssertTrue(
            app.staticTexts["この日の試合はありません"].waitForExistence(timeout: 5),
            "月を移っても前の日の試合が残っている"
        )

        app.buttons["今日"].firstMatch.tap()

        XCTAssertTrue(app.staticTexts[thisMonth].waitForExistence(timeout: 5), "今日の月に戻らない")
        XCTAssertTrue(
            app.buttons["gameCard"].firstMatch.waitForExistence(timeout: 5), "今日の試合が出ない"
        )
    }

    private var monthHeader: XCUIElement {
        app.staticTexts.matching(
            NSPredicate(format: "label MATCHES %@", "\\d{4}年\\d{1,2}月")
        ).firstMatch
    }
}
