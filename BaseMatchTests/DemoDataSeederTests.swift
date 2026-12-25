import Foundation
import SwiftData
import Testing

@testable import BaseMatch

/// 掲載画像の数字に矛盾が出ないことを確かめる。
@Suite("デモデータ")
@MainActor
struct DemoDataSeederTests {
    private static let battingOrderCount = 9

    private let context: ModelContext
    private let games: [Game]
    private let plateAppearances: [PlateAppearance]
    private let pitchingAppearances: [PitchingAppearance]
    private let inningScores: [InningScore]

    init() throws {
        let schema = Schema([
            MyTeam.self, Player.self, Game.self, InningScore.self,
            PlateAppearance.self, PitchingAppearance.self,
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        context = ModelContext(try ModelContainer(for: schema, configurations: configuration))
        try DemoDataSeeder.seed(context: context)
        games = try context.fetch(FetchDescriptor<Game>())
        plateAppearances = try context.fetch(
            FetchDescriptor<PlateAppearance>(sortBy: [SortDescriptor(\.createdAt)])
        )
        pitchingAppearances = try context.fetch(FetchDescriptor<PitchingAppearance>())
        inningScores = try context.fetch(FetchDescriptor<InningScore>())
    }

    @Test("回ごとの得点の合計が、試合の得点と一致する")
    func inningRunsMatchScore() {
        #expect(!games.isEmpty)
        for game in games {
            let scores = inningScores.filter { $0.gameId == game.id }
            #expect(scores.filter(\.isHome).reduce(0) { $0 + $1.runs } == game.homeScore)
            #expect(scores.filter { !$0.isHome }.reduce(0) { $0 + $1.runs } == game.awayScore)
        }
    }

    @Test("どの回も3アウトで終わり、打点が走者の数と合う")
    func everyInningIsPlayable() throws {
        for game in games {
            for inning in 1...(try #require(game.innings)) {
                let state = plateAppearances
                    .filter { $0.gameId == game.id && $0.inning == inning }
                    .reduce(InningState()) { $0.after($1) }
                #expect(state.outs == 3)
            }
        }
    }

    @Test("9人が打順どおりに回る")
    func battersFollowTheOrder() {
        for game in games {
            let names = plateAppearances.filter { $0.gameId == game.id }.map(\.batterName)
            let order = Array(names.prefix(Self.battingOrderCount))
            #expect(Set(order).count == Self.battingOrderCount)
            #expect(names.indices.allSatisfy { names[$0] == order[$0 % Self.battingOrderCount] })
        }
    }

    @Test("投手の失点が相手の得点と、投球回が試合の回数と一致する")
    func pitchingMatchesOpponentScore() throws {
        for game in games {
            let own = pitchingAppearances.filter { $0.gameId == game.id }
            #expect(own.reduce(0) { $0 + $1.runs } == game.opponentScore)
            #expect(own.reduce(0) { $0 + $1.outsPitched } == (try #require(game.innings)) * 3)
            #expect(own.allSatisfy { $0.earnedRuns <= $0.runs && $0.homeRunsAllowed <= $0.runs })
        }
    }

    @Test("後攻のチームが勝つ試合を置かない（最終回の裏が無いのに7回分の得点が出てしまう）")
    func noHomeWins() {
        #expect(games.allSatisfy { ($0.homeScore ?? 0) <= ($0.awayScore ?? 0) })
    }

    @Test("入れ直しても試合や打席が重複しない")
    func seedingTwiceReplacesData() throws {
        try DemoDataSeeder.seed(context: context)
        #expect(try context.fetchCount(FetchDescriptor<Game>()) == games.count)
        #expect(try context.fetchCount(FetchDescriptor<InningScore>()) == inningScores.count)
        #expect(try context.fetchCount(FetchDescriptor<PlateAppearance>()) == plateAppearances.count)
    }
}

/// 1打席ずつ走者とアウトを数え、起こりえない打席を見つける。
/// 得点は打点の合計から作っているので、得点と比べても打点の書き間違いには気づけない。
@MainActor
private struct InningState {
    var runners = 0
    var outs = 0

    func after(_ appearance: PlateAppearance) -> Self {
        let rbi = appearance.rbi ?? 0
        #expect(outs < 3, "3アウトのあとに打席がある")

        let next: Self
        switch appearance.resultDetail {
        case .single, .double, .triple, .e:
            #expect(rbi <= runners)
            next = Self(runners: runners + 1 - rbi, outs: outs)
        case .hr:
            #expect(rbi == runners + 1)
            next = Self(runners: 0, outs: outs)
        case .bb, .hbp:
            #expect(rbi == (runners == 3 ? 1 : 0))
            next = Self(runners: runners + 1 - rbi, outs: outs)
        case .sacFly:
            #expect(rbi == 1 && runners >= 1 && outs < 2)
            next = Self(runners: runners - rbi, outs: outs + 1)
        case .sacBunt:
            #expect(rbi == 0 && runners >= 1 && outs < 2)
            next = Self(runners: runners, outs: outs + 1)
        case .dp:
            #expect(rbi == 0 && runners >= 1 && outs < 2)
            next = Self(runners: runners - 1, outs: outs + 2)
        case .k, .ground, .fly, .line, .other:
            #expect(rbi == 0)
            next = Self(runners: runners, outs: outs + 1)
        }
        #expect((0...3).contains(next.runners))
        return next
    }
}
