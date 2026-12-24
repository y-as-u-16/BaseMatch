import XCTest

/// 打席記録の編集を画面操作で確認する。
/// 更新そのものは RepositoryTests が担保しているので、ここでは
/// 「既存の値が復元され、変更が一覧に反映されるか」を見る。
final class EditRecordTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-seedDemoData"]
        app.launch()
        Thread.sleep(forTimeInterval: 4)
    }

    func testEditPlateAppearanceRestoresAndSaves() throws {
        openTodaysGame()

        // デモデータの先頭の打者は「田中」、その1打席目が「二塁打」。
        let row = app.batterRow("田中")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "打者の行が見つからない")
        XCTAssertFalse(row.label.contains("本塁打"))
        row.tap()
        let appearance = app.buttons["plateAppearance"].firstMatch
        XCTAssertTrue(appearance.waitForExistence(timeout: 5), "打席の行が開かない")
        appearance.tap()

        // 既存の値が復元されている。二塁打が選択済みで、打者名も入っている。
        let nameField = app.textFields.firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "打者名の欄が無い")
        XCTAssertEqual(nameField.value as? String, "田中", "打者名が復元されていない")

        // 結果を本塁打に変えて保存する。
        let hrChip = app.descendants(matching: .any)
            .matching(identifier: "chip-hr").firstMatch
        XCTAssertTrue(hrChip.waitForExistence(timeout: 5), "本塁打チップが無い")
        hrChip.tap()
        Thread.sleep(forTimeInterval: 0.8)

        let save = app.buttons.containing(
            NSPredicate(format: "label CONTAINS %@", "登録する")
        ).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 5), "保存ボタンが無い")
        save.tap()
        Thread.sleep(forTimeInterval: 2)

        // 詳細画面に戻り、変更が反映されている。
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(row.label.contains("本塁打"), "変更が反映されていない: \(row.label)")
    }

    // MARK: - 部品

    private func openTodaysGame() {
        app.tabBars.buttons.element(boundBy: 1).tap()
        Thread.sleep(forTimeInterval: 1.5)

        let card = app.descendants(matching: .any)
            .matching(identifier: "gameCard").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10), "試合カードが見つからない")
        card.tap()
        Thread.sleep(forTimeInterval: 1.5)
    }
}
