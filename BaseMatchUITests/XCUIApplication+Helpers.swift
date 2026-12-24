import XCTest

extension XCUIApplication {
    /// 標準の Stepper は「－」「＋」の順に2つのボタンを持つ。ボタン名は OS が付けるため順番で選ぶ。
    func increase(_ identifier: String) {
        steppers[identifier].buttons.element(boundBy: 1).tap()
    }

    /// 試合詳細の打者の行。成績込みで1つのボタンにまとまっている。
    func batterRow(_ name: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + "、")).firstMatch
    }
}
