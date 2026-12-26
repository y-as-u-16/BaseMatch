import Foundation
import Testing

@testable import BaseMatch

/// 英語表示でもエラーの理由が日本語で出ていた（#85）。
@Suite("エラーの文言の言語")
@MainActor
struct ErrorLocalizationTests {
    struct InvalidOperation: CustomTestStringConvertible, Sendable {
        let testDescription: String
        let japanese: String
        let english: String
        let run: @MainActor @Sendable (AppStore) throws -> Void

        init(
            _ description: String,
            ja japanese: String,
            en english: String,
            run: @escaping @MainActor @Sendable (AppStore) throws -> Void
        ) {
            self.testDescription = description
            self.japanese = japanese
            self.english = english
            self.run = run
        }
    }

    nonisolated static let gameOperations: [InvalidOperation] = [
        InvalidOperation("自チームなしの試合", ja: "自チームを選択してください", en: "Select your team") {
            try createGame(in: $0, myTeamId: " ")
        },
        InvalidOperation("相手チーム名なしの試合", ja: "相手チーム名を入力してください", en: "Enter the opponent name") {
            try createGame(in: $0, awayTeamName: " ")
        },
        InvalidOperation("0イニングの試合", ja: "イニング数は1以上で入力してください", en: "Enter 1 or more innings") {
            try createGame(in: $0, innings: 0)
        },
        InvalidOperation("マイナスの得点", ja: "0以上の点数を入力してください", en: "Enter a score of 0 or more") {
            try createGame(in: $0, homeScore: -1)
        },
        InvalidOperation("無い試合の更新", ja: "試合が見つかりません", en: "Game not found") {
            try $0.updateGame(
                gameId: "missing", date: Date(), myTeamId: "team", awayTeamName: "相手", location: nil,
                innings: nil, homeScore: 0, awayScore: 0, isMyTeamHome: true, inningRuns: nil
            )
        },
    ]

    nonisolated static let recordOperations: [InvalidOperation] = [
        InvalidOperation("試合の指定がない打席", ja: "試合が指定されていません", en: "No game selected") {
            try addPlateAppearance(to: $0, gameId: " ")
        },
        InvalidOperation("無い試合への打席", ja: "試合が見つかりません", en: "Game not found") {
            try addPlateAppearance(to: $0, gameId: "missing")
        },
        InvalidOperation("打者名なしの打席", ja: "選手名を入力してください", en: "Enter the player name") {
            try addPlateAppearance(to: $0, batterName: " ")
        },
        InvalidOperation("0回の打席", ja: "イニングは1以上で入力してください", en: "Enter an inning of 1 or more") {
            try addPlateAppearance(to: $0, inning: 0)
        },
        InvalidOperation("マイナスの打点", ja: "打点は0以上で入力してください", en: "Enter 0 or more RBI") {
            try addPlateAppearance(to: $0, rbi: -1)
        },
        InvalidOperation("無い打席の更新", ja: "打席記録が見つかりません", en: "At-bat not found") {
            try $0.updatePlateAppearance(
                id: "missing", batterName: "田中", resultType: .hit, resultDetail: .single,
                inning: nil, rbi: nil
            )
        },
        InvalidOperation("試合の指定がない投球", ja: "試合が指定されていません", en: "No game selected") {
            try addPitchingAppearance(to: $0, gameId: " ")
        },
        InvalidOperation("無い試合への投球", ja: "試合が見つかりません", en: "Game not found") {
            try addPitchingAppearance(to: $0, gameId: "missing")
        },
        InvalidOperation("投手名なしの投球", ja: "選手名を入力してください", en: "Enter the player name") {
            try addPitchingAppearance(to: $0, pitcherName: " ")
        },
        InvalidOperation(
            "アウトなしの投球", ja: "投球回は1アウト以上で入力してください",
            en: "Enter at least 1 out for innings pitched"
        ) {
            try addPitchingAppearance(to: $0, outsPitched: 0)
        },
        InvalidOperation("マイナスの失点", ja: "0以上の値を入力してください", en: "Enter a value of 0 or more") {
            try addPitchingAppearance(to: $0, runs: -1)
        },
        InvalidOperation("無い投球の更新", ja: "投球記録が見つかりません", en: "Pitching record not found") {
            try $0.updatePitchingAppearance(
                id: "missing", pitcherName: "田中", outsPitched: 3, runs: 0, earnedRuns: 0,
                hitsAllowed: 0, walks: 0, strikeouts: 0, homeRunsAllowed: 0
            )
        },
    ]

    nonisolated static let rosterOperations: [InvalidOperation] = [
        InvalidOperation("名前なしの選手", ja: "選手名を入力してください", en: "Enter the player name") {
            try $0.createPlayer(name: " ", myTeamId: "team")
        },
        InvalidOperation(
            "同じ名前の選手", ja: "同じ名前の選手が登録されています",
            en: "A player with this name already exists"
        ) {
            try $0.createPlayer(name: "田中", myTeamId: "team")
        },
        InvalidOperation("無い選手の改名", ja: "選手が見つかりません", en: "Player not found") {
            try $0.renamePlayer(id: "missing", name: "新しい名前", myTeamId: "team")
        },
        InvalidOperation("無い選手をデフォルトに", ja: "選手が見つかりません", en: "Player not found") {
            try $0.setDefaultPlayer(id: "missing", myTeamId: "team")
        },
        InvalidOperation("名前なしのチーム", ja: "チーム名を入力してください", en: "Enter the team name") {
            try $0.createMyTeam(name: " ")
        },
        InvalidOperation("名前なしへのチームの改名", ja: "チーム名を入力してください", en: "Enter the team name") {
            try $0.renameMyTeam(id: "team", name: " ")
        },
        InvalidOperation("無いチームの改名", ja: "チームが見つかりません", en: "Team not found") {
            try $0.renameMyTeam(id: "missing", name: "新しい名前")
        },
        InvalidOperation("無いチームをデフォルトに", ja: "チームが見つかりません", en: "Team not found") {
            try $0.setDefaultMyTeam(id: "missing")
        },
    ]

    @Test(
        "入力の誤りや対象が無い理由は、アプリで選んだ言語で出て、切り替えにも追従する",
        arguments: gameOperations + recordOperations + rosterOperations
    )
    func reasonFollowsSelectedLanguage(operation: InvalidOperation) throws {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID().uuidString)"))
        let settings = AppSettings(defaults: defaults)
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()

        settings.language = .japanese
        #expect(displayedReason(of: operation, in: store) == operation.japanese)

        settings.language = .english
        #expect(displayedReason(of: operation, in: store) == operation.english)
    }

    private func displayedReason(of operation: InvalidOperation, in store: AppStore) -> String? {
        failureMessage { try operation.run(store) }.map { String(localized: $0) }
    }

    private static func createGame(
        in store: AppStore,
        myTeamId: String = "team",
        awayTeamName: String = "相手",
        innings: Int? = nil,
        homeScore: Int = 0
    ) throws {
        try store.createGame(
            id: "draft", date: Date(), myTeamId: myTeamId, awayTeamName: awayTeamName, location: nil,
            innings: innings, homeScore: homeScore, awayScore: 0, isMyTeamHome: true, inningRuns: nil
        )
    }

    private static func addPlateAppearance(
        to store: AppStore,
        gameId: String = "game1",
        batterName: String = "田中",
        inning: Int? = nil,
        rbi: Int? = nil
    ) throws {
        try store.addPlateAppearance(
            gameId: gameId, batterName: batterName, resultType: .hit, resultDetail: .single,
            inning: inning, rbi: rbi
        )
    }

    private static func addPitchingAppearance(
        to store: AppStore,
        gameId: String = "game1",
        pitcherName: String = "田中",
        outsPitched: Int = 3,
        runs: Int = 0
    ) throws {
        try store.addPitchingAppearance(
            gameId: gameId, pitcherName: pitcherName, outsPitched: outsPitched, runs: runs,
            earnedRuns: 0, hitsAllowed: 0, walks: 0, strikeouts: 0, homeRunsAllowed: 0
        )
    }
}
