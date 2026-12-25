import XCTest

/// 言語を切り替えたら、再起動せずに主要画面の文言がそろうことを確かめる（#63）。
final class LanguageSwitchTests: XCTestCase {
    private var app: XCUIApplication!

    private let japaneseText = "[ぁ-んァ-ヶ一-龠、]"
    /// OPS などの略語と「vs」は日本語表示でも使うため、3文字以上で小文字を含む語だけを見る。
    private let englishText = "[A-Za-z][a-z]{2,}|MY TEAM|OPPONENT"

    /// デモデータの名前は端末の言語で決まり、設定の言語には連動しない。
    private let japaneseDemoNames = [
        "イーストサイド", "グリーンズ", "ブルーシャークス", "レッドウィングス", "ゴールデンベアーズ",
        "シルバーホークス", "総合運動公園", "河川敷グラウンド", "市民球場", "東部球場",
        "田中", "佐藤", "鈴木", "高橋", "伊藤", "山本", "小林", "中村", "加藤",
    ]
    private let englishDemoNames = [
        "East Side", "Greens", "Blue Sharks", "Red Wings", "Golden Bears", "Silver Hawks",
        "Riverside Park", "Northgate Field", "City Stadium", "East Park",
        "Miller", "Carter", "Brooks", "Hayes", "Foster", "Reed", "Turner", "Palmer", "Bennett",
    ]

    override func setUpWithError() throws {
        // 画面ごとに残った文言をすべて集めるため、最初の失敗では止めない。
        continueAfterFailure = true
        XCUIDevice.shared.orientation = .portrait
    }

    func testSwitchingToEnglishLeavesNoJapanese() throws {
        launch(language: "ja")
        visitAllTabs()

        selectLanguage("English", settings: "設定を開く", picker: "言語", done: "Done")

        assertNoText(matching: japaneseText, ignoring: japaneseDemoNames)
    }

    func testSwitchingToJapaneseLeavesNoEnglish() throws {
        launch(language: "en")
        visitAllTabs()

        selectLanguage("日本語", settings: "Open settings", picker: "Language", done: "完了")

        assertNoText(matching: englishText, ignoring: englishDemoNames)
    }

    func testSwitchingBackToSystemFollowsDeviceLanguage() throws {
        launch(language: "ja")
        selectLanguage("English", settings: "設定を開く", picker: "言語", done: "Done")
        visitAllTabs()

        selectLanguage("System", settings: "Open settings", picker: "Language", done: "完了")

        assertNoText(matching: englishText, ignoring: [])
    }

    // MARK: - 部品

    private func launch(language: String) {
        app = XCUIApplication()
        app.launchArguments = [
            "-seedDemoData", "-resetAppSettings", "-AppleLanguages", "(\(language))",
        ]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 2).waitForExistence(timeout: 15))
    }

    /// 一度表示した画面は作り直されないため、切り替え前に開いておかないと再現しない。
    private func visitAllTabs() {
        for index in [1, 2, 0] {
            openTab(index)
        }
    }

    private func openTab(_ index: Int) {
        app.tabBars.buttons.element(boundBy: index).tap()
        Thread.sleep(forTimeInterval: 1)
    }

    private func selectLanguage(
        _ language: String, settings: String, picker: String, done: String
    ) {
        app.buttons[settings].firstMatch.tap()
        let row = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", picker)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "\(picker) の行が無い")
        row.tap()
        let choice = app.buttons.matching(NSPredicate(format: "label == %@", language)).firstMatch
        XCTAssertTrue(choice.waitForExistence(timeout: 5), "\(language) の選択肢が無い")
        choice.tap()
        let doneButton = app.buttons[done].firstMatch
        XCTAssertTrue(doneButton.waitForExistence(timeout: 5), "設定画面の言語が変わらない")
        Thread.sleep(forTimeInterval: 1)
        if done == "Done" {
            assertCurrentScreen("設定", hasNoText: japaneseText, ignoring: japaneseDemoNames)
        } else {
            assertCurrentScreen("設定", hasNoText: englishText, ignoring: englishDemoNames)
        }
        doneButton.tap()
        XCTAssertTrue(doneButton.waitForNonExistence(timeout: 5), "設定画面が閉じない")
    }

    private func assertNoText(matching pattern: String, ignoring demoNames: [String]) {
        assertCurrentScreen("ホーム", hasNoText: pattern, ignoring: demoNames)

        openTab(1)
        assertCurrentScreen("記録", hasNoText: pattern, ignoring: demoNames)

        app.buttons.matching(identifier: "gameCard").firstMatch.tap()
        Thread.sleep(forTimeInterval: 1)
        assertCurrentScreen("試合詳細", hasNoText: pattern, ignoring: demoNames)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        Thread.sleep(forTimeInterval: 1)

        openTab(2)
        assertCurrentScreen("成績", hasNoText: pattern, ignoring: demoNames)
    }

    private func assertCurrentScreen(
        _ screen: String, hasNoText pattern: String, ignoring demoNames: [String]
    ) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "\(name)-\(screen)"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        do {
            let leftovers = visibleLabels(in: try app.snapshot())
                .map { label in
                    demoNames.reduce(label) { $0.replacingOccurrences(of: $1, with: "") }
                }
                .filter { $0.range(of: pattern, options: .regularExpression) != nil }
            XCTAssertTrue(leftovers.isEmpty, "\(screen)に前の言語が残っている: \(leftovers)")
        } catch {
            XCTFail("\(screen)の内容を読めない: \(error)")
        }
    }

    /// 成績の表の行は .other になる。画像とスクロールバーの読み上げは OS が付ける文言なので対象にしない。
    /// 標準カレンダーのボタンの読み上げも端末の言語で決まるため、画面に見える文字だけを見る。
    private func visibleLabels(
        in element: any XCUIElementSnapshot, isInCalendar: Bool = false
    ) -> [String] {
        let isInCalendar = isInCalendar || element.identifier == "gameCalendar"
        let appTextTypes: [XCUIElement.ElementType] = isInCalendar
            ? [.staticText] : [.staticText, .button, .navigationBar, .other]
        let spokenValue = isInCalendar ? nil : element.value as? String
        let isScrollBar = element.label.localizedCaseInsensitiveContains("scroll bar")
            || element.label.contains("スクロールバー")
        return (appTextTypes.contains(element.elementType) && !isScrollBar ? [element.label] : [])
            + [spokenValue].compactMap { $0 }
            + element.children.flatMap { visibleLabels(in: $0, isInCalendar: isInCalendar) }
    }
}
