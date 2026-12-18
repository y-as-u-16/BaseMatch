import Foundation

/// 投手成績の入力で、値どうしの矛盾を防ぐ規則。
enum PitchingInputRules {
    static let maxOuts = 99

    /// 自責点は失点の一部なので、失点を減らしたら自責点も同じだけまで下げる。
    static func settingRuns(_ runs: Int, earnedRuns: Int) -> (runs: Int, earnedRuns: Int) {
        (runs, min(earnedRuns, runs))
    }

    /// 自責点を増やしたら、失点も同じだけまで上げる。
    static func settingEarnedRuns(_ earnedRuns: Int, runs: Int) -> (runs: Int, earnedRuns: Int) {
        (max(runs, earnedRuns), earnedRuns)
    }

    /// 「＋」は 1 回ずつ。端数（1/3 回）があれば次の回の区切りまで上げる。
    static func increasedOuts(_ outs: Int) -> Int {
        min(maxOuts, (outs / 3 + 1) * 3)
    }

    /// 「－」は 1 回ずつ。端数があればその回の区切りまで下げ、1/3 回だけ多い入力を戻せるようにする。
    static func decreasedOuts(_ outs: Int) -> Int {
        let remainder = outs % 3
        let lowered = remainder == 0 ? outs - 3 : outs - remainder
        return max(1, lowered)
    }
}
