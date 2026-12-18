import Foundation

/// 打席入力画面が持つ下書き。
struct PlateAppearanceDraft: Equatable, Sendable {
    var batterName: String
    var inning = 1
    var rbi = 0
    var selected: PlateAppearanceResultOption?

    /// 本塁打は打者自身が必ず生還するため、打点は最低 1 になる。
    var minimumRBI: Int { selected?.detail == .hr ? 1 : 0 }

    mutating func select(_ option: PlateAppearanceResultOption) {
        selected = option
        rbi = max(rbi, minimumRBI)
    }

    mutating func decreaseRBI() {
        rbi = max(minimumRBI, rbi - 1)
    }

    /// 続けて入力する次の打席。イニングだけを引き継ぎ、打者は nextBatter で決める。
    func next(roster: [String]) -> PlateAppearanceDraft {
        PlateAppearanceDraft(
            batterName: Self.nextBatter(after: batterName, roster: roster),
            inning: inning
        )
    }

    /// 名簿に載っている打者なら、登録順を打順とみなして次の選手にする（最後の次は先頭）。
    /// 名簿に無い打者は自分の打席だけを付ける使い方が多いため、同じ名前を残す。
    static func nextBatter(after current: String, roster: [String]) -> String {
        let name = current.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let index = roster.firstIndex(of: name) else { return name }
        return roster[(index + 1) % roster.count]
    }
}
