import XCTest

/// 打席を続けて入力する「保存して次へ」を画面操作で確認する。
final class ContinuousPlateAppearanceTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        // LaunchTests が横向きのまま終わることがある。
        XCUIDevice.shared.orientation = .portrait
    }

    func testSaveAndNextKeepsInningAndResetsOthers() throws {
        launch()
        openPlateAppearanceInput()

        let initialInning = try count("inningStepper")
        app.increase("inningStepper")
        app.increase("rbiStepper")
        let inning = initialInning + 1
        XCTAssertEqual(try count("inningStepper"), inning)
        XCTAssertEqual(try count("rbiStepper"), 1)

        enterBatter("一番")
        tapChip("hr")
        saveAndNextButton.tap()

        XCTAssertTrue(summaryContaining("保存しました").waitForExistence(timeout: 5), "保存できたことが表示されていない")
        XCTAssertEqual(try count("inningStepper"), inning, "イニングを引き継いでいない")
        XCTAssertEqual(try count("rbiStepper"), 0, "打点が 0 に戻っていない")
        // デモのチームは名簿が空なので、名簿に無い打者として同じ名前が残る。
        XCTAssertEqual(batterField.value as? String, "一番", "名簿に無い打者の名前が残っていない")
        XCTAssertFalse(saveAndNextButton.isEnabled, "結果が未選択なのに保存できる")
        XCTAssertTrue(
            app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "一番"))
                .firstMatch.exists,
            "保存できたことが表示されていない"
        )

        enterBatter("二番")
        tapChip("k")
        app.buttons["登録する"].firstMatch.tap()

        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "「登録する」で画面が閉じない")
        XCTAssertTrue(app.staticTexts["一番"].waitForExistence(timeout: 5), "1打席目が無い")
        XCTAssertTrue(app.staticTexts["二番"].waitForExistence(timeout: 5), "2打席目が無い")

        addButton.tap()
        XCTAssertTrue(batterField.waitForExistence(timeout: 5))
        XCTAssertEqual(try count("inningStepper"), inning, "開き直したときに最後のイニングから始まらない")
    }

    func testBlankNameKeepsInput() throws {
        launch()
        openPlateAppearanceInput()
        tapChip("hr")
        saveAndNextButton.tap()
        XCTAssertTrue(summaryContaining("保存しました").waitForExistence(timeout: 5))
        enterBatter("")

        app.increase("rbiStepper")
        tapChip("k")
        saveAndNextButton.tap()

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "打者名が空なのに警告が出ない")
        alert.buttons.firstMatch.tap()
        XCTAssertEqual(try count("rbiStepper"), 1, "打点が消えた")
        XCTAssertTrue(app.buttons["chip-k"].isSelected, "選んだ結果が消えた")
    }

    func testEditScreenHasNoSaveAndNext() throws {
        launch()
        openTodaysGame()
        let row = app.batterRow("田中")
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        // 打者の行を開くと打席が並び、その行のタップで編集を開く。
        row.tap()
        app.buttons["plateAppearance"].firstMatch.tap()

        XCTAssertTrue(app.buttons["登録する"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(saveAndNextButton.exists, "編集画面に「保存して次へ」が出ている")
    }

    func testButtonsStayUsableAtLargestTextSize() throws {
        launch(extraArguments: [
            "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityXXXL",
        ])
        openPlateAppearanceInput()

        let save = app.buttons["登録する"].firstMatch
        XCTAssertTrue(saveAndNextButton.waitForExistence(timeout: 5))
        let screen = app.windows.firstMatch.frame
        XCTAssertTrue(screen.contains(save.frame), "「登録する」が画面からはみ出している")
        XCTAssertTrue(screen.contains(saveAndNextButton.frame), "「保存して次へ」が画面からはみ出している")
        XCTAssertFalse(save.frame.intersects(saveAndNextButton.frame), "ボタンが重なっている")

        attachScreenshot(named: "save-bar-largest-text")

        tapChip("single")
        saveAndNextButton.tap()
        XCTAssertTrue(summaryContaining("保存しました").waitForExistence(timeout: 5))
        XCTAssertTrue(screen.contains(save.frame), "保存後に「登録する」が画面からはみ出している")
        Thread.sleep(forTimeInterval: 1)
        XCTAssertGreaterThanOrEqual(
            summaryContaining("保存しました").frame.minY, app.navigationBars.firstMatch.frame.maxY,
            "保存の知らせがナビゲーションバーに隠れている"
        )
        batterField.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        attachScreenshot(named: "saved-with-keyboard-largest-text")
        XCTAssertLessThanOrEqual(
            batterField.frame.maxY, saveAndNextButton.frame.minY,
            "キーボードとボタンで打者名の欄が隠れている"
        )
        XCTAssertGreaterThanOrEqual(
            batterField.frame.minY, app.navigationBars.firstMatch.frame.maxY,
            "打者名の欄がナビゲーションバーに隠れている"
        )
    }

    func testLabelsDoNotWrapAtXXXLargeTextSize() throws {
        launch(extraArguments: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL",
        ])
        openPlateAppearanceInput()

        attachScreenshot(named: "save-bar-xxxlarge-text")
        XCTAssertEqual(
            saveAndNextButton.frame.height,
            app.buttons["登録する"].firstMatch.frame.height,
            accuracy: 1,
            "「保存して次へ」が折り返している"
        )
    }

    func testEnglishLabel() throws {
        launch(language: "en")
        openPlateAppearanceInput()

        XCTAssertTrue(app.buttons["Save & Next"].firstMatch.waitForExistence(timeout: 5))
    }

    // MARK: - 部品

    private func attachScreenshot(named name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private var saveAndNextButton: XCUIElement {
        app.buttons["saveAndNext"].firstMatch
    }

    private var addButton: XCUIElement {
        app.descendants(matching: .any).matching(identifier: "addPlateAppearance").firstMatch
    }

    private var batterField: XCUIElement { app.textFields.firstMatch }

    /// 空の TextField は value にプレースホルダーを返す。
    private var isBatterFieldEmpty: Bool {
        let value = batterField.value as? String ?? ""
        return value.isEmpty || value == batterField.placeholderValue
    }

    private func launch(language: String = "ja", extraArguments: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-seedDemoData", "-resetAppSettings", "-AppleLanguages", "(\(language))"]
            + extraArguments
        app.launch()
    }

    private func openTodaysGame() {
        let recordTab = app.tabBars.buttons.element(boundBy: 1)
        XCTAssertTrue(recordTab.waitForExistence(timeout: 15))
        recordTab.tap()
        let card = app.descendants(matching: .any).matching(identifier: "gameCard").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "試合カードが見つからない")
        card.tap()
    }

    private func openPlateAppearanceInput() {
        openTodaysGame()
        XCTAssertTrue(addButton.waitForExistence(timeout: 10), "打席の追加ボタンが無い")
        for _ in 0..<5 where !addButton.isHittable { app.swipeUp() }
        addButton.tap()
        XCTAssertTrue(batterField.waitForExistence(timeout: 10), "打席の入力画面が開かない")
    }

    private func enterBatter(_ name: String) {
        // 右寄せの欄なので、中央を押すとカーソルが文字の前に入り、消せない。
        batterField.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        if !isBatterFieldEmpty, let current = batterField.value as? String {
            batterField.typeText(
                String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count)
            )
        }
        batterField.typeText(name)
    }

    private func tapChip(_ detail: String) {
        let chip = app.descendants(matching: .any).matching(identifier: "chip-\(detail)").firstMatch
        // isHittable は下部のボタンに隠れていても true になるため、位置で判定する。
        // チップは LazyVGrid の中にあり、画面外ではまだ作られず frame が 0 になるため、存在も見る。
        for _ in 0..<8 where !chip.exists || chip.frame.midY > saveAndNextButton.frame.minY {
            app.swipeUp(velocity: .slow)
        }
        chip.tap()
    }

    private func summaryContaining(_ text: String) -> XCUIElement {
        app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func count(_ stepper: String) throws -> Int {
        let label = app.steppers[stepper].label
        return try XCTUnwrap(Int(label.filter(\.isNumber)), "数が読めない: \(label)")
    }

    private func scrollToBatter(_ name: String) -> Bool {
        let row = app.batterRow(name)
        for _ in 0..<5 where !row.exists { app.swipeUp(velocity: .slow) }
        return row.waitForExistence(timeout: 5)
    }
}
