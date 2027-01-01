import Foundation

/// 成績画面の上に大きく出す、部門ごとの1位。
nonisolated struct StatLeader: Equatable, Sendable {
    let playerName: String
    let value: String
}

struct BattingLeaders: Equatable, Sendable {
    let average: StatLeader?
    let homeRuns: StatLeader?
    let rbi: StatLeader?

    /// 打数・本塁打・打点が無い選手は1位にしない。同じ値なら渡された順で先の選手を選ぶ。
    static func from(_ rows: [NamedBattingStats]) -> Self {
        Self(
            average: leader(rows.filter { $0.stats.ab > 0 }, value: \.averageLabel) {
                Double($0.hits) / Double($0.ab)
            },
            homeRuns: leader(rows.filter { $0.stats.hr > 0 }, value: { "\($0.hr)" }) { Double($0.hr) },
            rbi: leader(rows.filter { $0.stats.rbi > 0 }, value: { "\($0.rbi)" }) { Double($0.rbi) }
        )
    }

    private static func leader(
        _ rows: [NamedBattingStats],
        value: (BattingStats) -> String,
        score: (BattingStats) -> Double
    ) -> StatLeader? {
        guard let first = rows.first else { return nil }
        let best = rows.dropFirst().reduce(first) { score($1.stats) > score($0.stats) ? $1 : $0 }
        return StatLeader(playerName: best.playerName, value: value(best.stats))
    }
}

struct PitchingLeaders: Equatable, Sendable {
    let era: StatLeader?
    let strikeouts: StatLeader?
    let innings: StatLeader?

    /// 防御率だけは小さいほど上位。投球回が無い選手は計算できないため除く。
    static func from(_ rows: [NamedPitchingStats]) -> Self {
        Self(
            era: leader(rows.filter { $0.stats.outsPitched > 0 }, value: \.eraLabel) {
                -Double($0.earnedRuns) / Double($0.outsPitched)
            },
            strikeouts: leader(rows.filter { $0.stats.strikeouts > 0 }, value: { "\($0.strikeouts)" }) {
                Double($0.strikeouts)
            },
            innings: leader(rows.filter { $0.stats.outsPitched > 0 }, value: \.inningsLabel) {
                Double($0.outsPitched)
            }
        )
    }

    private static func leader(
        _ rows: [NamedPitchingStats],
        value: (PitchingStats) -> String,
        score: (PitchingStats) -> Double
    ) -> StatLeader? {
        guard let first = rows.first else { return nil }
        let best = rows.dropFirst().reduce(first) { score($1.stats) > score($0.stats) ? $1 : $0 }
        return StatLeader(playerName: best.playerName, value: value(best.stats))
    }
}
