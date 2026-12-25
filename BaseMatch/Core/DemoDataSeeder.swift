import Foundation
import SwiftData

/// App Store 掲載用スクリーンショットのためにデモデータを投入する。
/// 起動引数 `-seedDemoData` が渡されたときだけ動く開発用の仕組みで、
/// 通常起動では一切呼ばれない。
@MainActor
enum DemoDataSeeder {
    static var isRequested: Bool {
        CommandLine.arguments.contains("-seedDemoData")
    }

    /// ラインスコアの見た目を9回制でも確認できるようにする検証用スイッチ。
    private static var inningsPerGame: Int {
        CommandLine.arguments.contains("-seedNineInnings") ? 9 : 7
    }

    /// 掲載画像は言語ごとに差し替えるため、名前も表示言語に合わせる。
    /// UI 文言ではないので String Catalog には載せない。
    private static var isEnglish: Bool {
        Bundle.main.preferredLocalizations.first?.hasPrefix("en") ?? false
    }

    static func seed(context: ModelContext) throws {
        try clearAll(context: context)

        let names = isEnglish ? DemoNames.english : DemoNames.japanese
        let now = Date()
        let team = MyTeam(name: names.myTeam, isDefault: true, displayOrder: 0)
        context.insert(team)

        for plan in DemoGamePlan.all {
            let date = Calendar.current.date(byAdding: .day, value: plan.dayOffset, to: now) ?? now
            let game = makeGame(plan, names: names, teamId: team.id, date: date)
            context.insert(game)
            insertInningScores(plan, game: game, context: context)
            insertPlateAppearances(plan, batters: names.batters, game: game, context: context)
            insertPitchingAppearances(plan, pitchers: names.pitchers, game: game, context: context)
        }

        try context.save()
    }

    private static func makeGame(
        _ plan: DemoGamePlan, names: DemoNames, teamId: String, date: Date
    ) -> Game {
        let mine = plan.myRuns.reduce(0, +)
        let theirs = plan.opponentRuns.reduce(0, +)
        return Game(
            date: Calendar.current.startOfDay(for: date),
            location: names.venues[plan.venue],
            myTeamId: teamId,
            awayTeamName: names.opponents[plan.opponent],
            homeScore: plan.isMyTeamHome ? mine : theirs,
            awayScore: plan.isMyTeamHome ? theirs : mine,
            createdAt: date,
            innings: inningsPerGame,
            isMyTeamHome: plan.isMyTeamHome
        )
    }

    private static func insertInningScores(_ plan: DemoGamePlan, game: Game, context: ModelContext) {
        for (runs, isHome) in [(plan.myRuns, plan.isMyTeamHome), (plan.opponentRuns, !plan.isMyTeamHome)] {
            for index in 0..<inningsPerGame {
                context.insert(
                    InningScore(
                        gameId: game.id,
                        inning: index + 1,
                        isHome: isHome,
                        runs: index < runs.count ? runs[index] : 0
                    )
                )
            }
        }
    }

    private static func insertPlateAppearances(
        _ plan: DemoGamePlan, batters: [String], game: Game, context: ModelContext
    ) {
        let atBats = plan.innings.enumerated().flatMap { index, inning in
            inning.map { (inning: index + 1, atBat: $0) }
        }
        for (index, entry) in atBats.enumerated() {
            guard let option = PlateAppearanceResultOption.all.first(where: { $0.detail == entry.atBat.detail })
            else { continue }
            context.insert(
                PlateAppearance(
                    gameId: game.id,
                    batterName: batters[index % batters.count],
                    inning: entry.inning,
                    resultType: option.type,
                    resultDetail: option.detail,
                    rbi: entry.atBat.rbi,
                    // 同じ時刻だと打順が崩れる。未来にすると、続けて入力した打席より後ろに並ぶ。
                    createdAt: game.createdAt.addingTimeInterval(Double(index - atBats.count))
                )
            )
        }
    }

    private static func insertPitchingAppearances(
        _ plan: DemoGamePlan, pitchers: [String], game: Game, context: ModelContext
    ) {
        for pitch in plan.pitching {
            context.insert(
                PitchingAppearance(
                    gameId: game.id,
                    pitcherName: pitchers[pitch.pitcher],
                    outsPitched: pitch.outs,
                    runs: pitch.runs,
                    earnedRuns: pitch.earnedRuns,
                    hitsAllowed: pitch.hits,
                    walks: pitch.walks,
                    strikeouts: pitch.strikeouts,
                    homeRunsAllowed: pitch.homeRuns,
                    createdAt: game.createdAt
                )
            )
        }
    }

    private static func clearAll(context: ModelContext) throws {
        try context.delete(model: PlateAppearance.self)
        try context.delete(model: PitchingAppearance.self)
        try context.delete(model: InningScore.self)
        try context.delete(model: Game.self)
        try context.delete(model: MyTeam.self)
        try context.save()
    }
}

/// 架空の名前だけを使う（App Review Guideline 2.3.9）。
/// batters は1番からの打順。指名打者は置かないので、pitchers も打順に入れる。
private struct DemoNames {
    let myTeam: String
    let opponents: [String]
    let venues: [String]
    let batters: [String]
    let pitchers: [String]

    static let japanese = DemoNames(
        myTeam: "イーストサイド",
        opponents: ["グリーンズ", "ブルーシャークス", "レッドウィングス", "ゴールデンベアーズ", "シルバーホークス"],
        venues: ["総合運動公園", "河川敷グラウンド", "市民球場", "東部球場"],
        batters: ["田中", "佐藤", "鈴木", "高橋", "伊藤", "山本", "小林", "中村", "加藤"],
        pitchers: ["山本", "中村", "小林"]
    )

    static let english = DemoNames(
        myTeam: "East Side",
        opponents: ["Greens", "Blue Sharks", "Red Wings", "Golden Bears", "Silver Hawks"],
        venues: ["Riverside Park", "Northgate Field", "City Stadium", "East Park"],
        batters: ["Miller", "Carter", "Brooks", "Hayes", "Foster", "Reed", "Turner", "Palmer", "Bennett"],
        pitchers: ["Reed", "Palmer", "Turner"]
    )
}
