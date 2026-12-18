import Foundation

/// 打席入力画面が持つ下書き。
struct PlateAppearanceDraft: Equatable, Sendable {
    var batterName: String
    var inning = 1
    var rbi = 0
    var selected: PlateAppearanceResultOption?

    /// 続けて入力する次の打席。前の打者のまま誤って記録しないよう、打者名も引き継がない。
    func next() -> PlateAppearanceDraft {
        PlateAppearanceDraft(batterName: "", inning: inning)
    }
}
