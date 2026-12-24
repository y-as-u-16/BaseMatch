import Foundation
import Testing

@testable import BaseMatch

private func plate(
    _ batterName: String,
    _ type: PlateAppearanceResultType,
    _ detail: PlateAppearanceResultDetail,
    rbi: Int? = nil
) -> PlateAppearance {
    PlateAppearance(
        id: UUID().uuidString,
        gameId: "game-1",
        batterName: batterName,
        resultType: type,
        resultDetail: detail,
        rbi: rbi,
        createdAt: Date(timeIntervalSince1970: 0)
    )
}

@Suite("試合詳細の打者ごとのまとめ")
struct BatterLineTests {
    @Test("最初に出てきた順に打者を並べ、打席は渡された順のまま")
    func keepsFirstAppearanceOrder() {
        let lines = BatterLine.from([
            plate("佐藤", .hit, .single),
            plate("田中", .out, .k),
            plate("佐藤", .out, .fly),
        ])
        #expect(lines.map(\.playerName) == ["佐藤", "田中"])
        #expect(lines[0].appearances.map(\.resultDetail) == [.single, .fly])
    }

    @Test("打者ごとに打数・安打・打点を数える。打点なしは 0 とみなす")
    func countsStatsPerBatter() {
        let lines = BatterLine.from([
            plate("佐藤", .hit, .hr, rbi: 3),
            plate("佐藤", .out, .k, rbi: nil),
            plate("田中", .out, .ground, rbi: 1),
        ])
        #expect(lines[0].stats.ab == 2)
        #expect(lines[0].stats.hits == 1)
        #expect(lines[0].stats.rbi == 3)
        #expect(lines[1].stats.rbi == 1)
    }

    @Test("打席が無ければ空")
    func emptyWhenNoAppearances() {
        #expect(BatterLine.from([]).isEmpty)
    }
}

@Suite("成績の部門ごとの1位")
struct StatLeadersTests {
    private func batting(
        _ name: String, ab: Int, hits: Int, hr: Int = 0, rbi: Int = 0
    ) -> NamedBattingStats {
        var stats = BattingStats.empty
        stats.ab = ab
        stats.hits = hits
        stats.hr = hr
        stats.rbi = rbi
        return NamedBattingStats(playerName: name, stats: stats)
    }

    private func pitching(
        _ name: String, outs: Int, earnedRuns: Int, strikeouts: Int = 0
    ) -> NamedPitchingStats {
        var stats = PitchingStats.empty
        stats.outsPitched = outs
        stats.earnedRuns = earnedRuns
        stats.strikeouts = strikeouts
        return NamedPitchingStats(playerName: name, stats: stats)
    }

    @Test("打撃は部門ごとに最も大きい選手を選ぶ")
    func battingLeaders() {
        let leaders = BattingLeaders.from([
            batting("田中", ab: 10, hits: 5, hr: 0, rbi: 2),
            batting("佐藤", ab: 10, hits: 4, hr: 2, rbi: 8),
        ])
        #expect(leaders.average == StatLeader(playerName: "田中", value: ".500"))
        #expect(leaders.homeRuns == StatLeader(playerName: "佐藤", value: "2"))
        #expect(leaders.rbi == StatLeader(playerName: "佐藤", value: "8"))
    }

    @Test("打率は安打の数でなく率で比べる")
    func averageComparesRateNotHits() {
        let leaders = BattingLeaders.from([
            batting("田中", ab: 10, hits: 4), batting("佐藤", ab: 2, hits: 1),
        ])
        #expect(leaders.average?.playerName == "佐藤")
    }

    @Test("防御率は自責点の数でなく率で比べる")
    func eraComparesRateNotEarnedRuns() {
        let leaders = PitchingLeaders.from([
            pitching("山本", outs: 3, earnedRuns: 1), pitching("中村", outs: 27, earnedRuns: 2),
        ])
        #expect(leaders.era?.playerName == "中村")
    }

    @Test("打数・本塁打・打点が無ければ1位を出さない")
    func battingLeadersAreNilWithoutRecords() {
        let leaders = BattingLeaders.from([batting("田中", ab: 0, hits: 0)])
        #expect(leaders.average == nil)
        #expect(leaders.homeRuns == nil)
        #expect(leaders.rbi == nil)
    }

    @Test("同じ値なら先に並んでいる選手を選ぶ")
    func tieKeepsFirst() {
        let leaders = BattingLeaders.from([
            batting("田中", ab: 4, hits: 2), batting("佐藤", ab: 2, hits: 1),
        ])
        #expect(leaders.average?.playerName == "田中")
    }

    @Test("防御率は小さい選手が1位。投球回が無い選手は選ばない")
    func pitchingLeaders() {
        let leaders = PitchingLeaders.from([
            pitching("登板なし", outs: 0, earnedRuns: 0),
            pitching("山本", outs: 21, earnedRuns: 4, strikeouts: 5),
            pitching("中村", outs: 18, earnedRuns: 1, strikeouts: 9),
        ])
        #expect(leaders.era?.playerName == "中村")
        #expect(leaders.strikeouts == StatLeader(playerName: "中村", value: "9"))
        #expect(leaders.innings?.playerName == "山本")
    }
}

@Suite("一覧の短い日付")
struct GameDayLabelTests {
    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test("今年の試合は月日だけ")
    func omitsCurrentYear() {
        let label = day(2026, 11, 9).gameDayLabel(locale: Locale(identifier: "ja"), now: day(2026, 12, 24))
        #expect(label == "11月9日")
    }

    @Test("別の年の試合は年も出す")
    func includesOtherYear() {
        let label = day(2025, 12, 31).gameDayLabel(locale: Locale(identifier: "en_US"), now: day(2026, 1, 1))
        #expect(label == "Dec 31, 2025")
    }
}

@Suite("カレンダーに渡す日付")
@MainActor
struct GameCalendarComponentsTests {
    @Test("和暦の端末でも、平成の日付が同じ日付に戻る")
    func keepsEraInJapaneseCalendar() throws {
        let gregorian = Calendar(identifier: .gregorian)
        let date = try #require(gregorian.date(from: DateComponents(year: 2019, month: 4, day: 15)))
        let japanese = Calendar(identifier: .japanese)

        let components = GameCalendarView.components(date, calendar: japanese)

        #expect(japanese.date(from: components) == date)
    }
}

@Suite("投手の行の文言")
struct PitcherLineLabelTests {
    @Test("失点と自責点を取り違えない", arguments: [
        ("ja", "被安打1 失点2 自責3 四死球4 奪三振5"), ("en", "1 H, 2 R, 3 ER, 4 BB, 5 K"),
    ])
    func order(language: String, expected: String) {
        var label = L10n.pitcherLine(hits: 1, runs: 2, earnedRuns: 3, walks: 4, strikeouts: 5)
        label.locale = Locale(identifier: language)
        #expect(String(localized: label) == expected)
    }
}

@Suite("試合日に選べる範囲")
@MainActor
struct SelectableDatesTests {
    @Test("端末の暦によらず西暦2000年から選べる", arguments: [Calendar.Identifier.gregorian, .japanese, .buddhist])
    func startsIn2000(identifier: Calendar.Identifier) throws {
        let gregorian = Calendar(identifier: .gregorian)
        let now = try #require(gregorian.date(from: DateComponents(year: 2026, month: 12, day: 24)))

        let range = CreateGameView.selectableDates(now: now, calendar: Calendar(identifier: identifier))

        #expect(gregorian.dateComponents([.year, .month, .day], from: range.lowerBound)
            == DateComponents(year: 2000, month: 1, day: 1))
        #expect(range.contains(now))
    }
}
