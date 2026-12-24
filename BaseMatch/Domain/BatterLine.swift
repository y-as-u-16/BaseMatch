import Foundation

/// 1試合分の、打者ひとりのまとめ。
struct BatterLine: Identifiable {
    let playerName: String
    let appearances: [PlateAppearance]
    let stats: BattingStats

    var id: String { playerName }

    /// 渡された順で最初に出てきた打者から並べる。回の順に渡せば打順に近い並びになる。
    static func from(_ appearances: [PlateAppearance]) -> [Self] {
        let grouped = Dictionary(grouping: appearances, by: \.batterName)
        var seen = Set<String>()
        return appearances
            .map(\.batterName)
            .filter { seen.insert($0).inserted }
            .map { name in
                let own = grouped[name] ?? []
                return Self(playerName: name, appearances: own, stats: BattingStats.from(own))
            }
    }
}
