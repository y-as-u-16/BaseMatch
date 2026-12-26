import Foundation
import SQLite3
import SwiftData
import Testing

@testable import BaseMatch

/// 保存の失敗を実際の SQLite で起こし、操作前の状態に戻ることを確かめる（#62）。
@Suite("保存に失敗したとき")
@MainActor
struct SaveFailureTests {
    struct WriteOperation: CustomTestStringConvertible, Sendable {
        let testDescription: String
        let blockedTable: String
        let run: @MainActor @Sendable (Fixture) throws -> Void

        init(
            _ description: String,
            blocking table: String,
            run: @escaping @MainActor @Sendable (Fixture) throws -> Void
        ) {
            self.testDescription = "\(description)（\(table) で失敗）"
            self.blockedTable = table
            self.run = run
        }
    }

    nonisolated static let operations: [WriteOperation] = [
        WriteOperation("試合の作成", blocking: "ZGAME") {
            try $0.games.createGame(date: Date(), myTeamId: "team", awayTeamName: "新しい相手")
        },
        WriteOperation("試合の更新", blocking: "ZGAME") {
            try $0.games.updateGame(
                gameId: "game1", date: Date(), myTeamId: "other", awayTeamName: "変更後",
                homeScore: 9, awayScore: 9, isMyTeamHome: false
            )
        },
        WriteOperation("試合の更新", blocking: "ZINNINGSCORE") {
            try $0.games.updateGame(
                gameId: "game1", date: Date(), myTeamId: "other", awayTeamName: "変更後",
                homeScore: 9, awayScore: 9, isMyTeamHome: false,
                inningRuns: (home: [5, 5], away: [4, 4])
            )
        },
        WriteOperation("打席の追加", blocking: "ZPLATEAPPEARANCE") {
            try $0.games.addPlateAppearance(
                gameId: "game1", batterName: "田中", resultType: .hit, resultDetail: .single
            )
        },
        WriteOperation("投球の追加", blocking: "ZPITCHINGAPPEARANCE") {
            try $0.games.addPitchingAppearance(
                gameId: "game1", pitcherName: "田中", outsPitched: 3, runs: 0, earnedRuns: 0,
                hitsAllowed: 0, walks: 0, strikeouts: 0, homeRunsAllowed: 0
            )
        },
        WriteOperation("試合の作成", blocking: "ZINNINGSCORE") {
            try $0.games.createGame(
                date: Date(), myTeamId: "team", awayTeamName: "新しい相手",
                inningRuns: (home: [5, 5], away: [4, 4])
            )
        },
        WriteOperation("イニング得点の入れ替え", blocking: "ZINNINGSCORE") {
            try $0.games.replaceInningScores(gameId: "game1", home: [5, 5], away: [4, 4])
        },
        WriteOperation("イニング得点の入れ替え", blocking: "ZGAME") {
            try $0.games.replaceInningScores(gameId: "game1", home: [5, 5], away: [4, 4])
        },
        WriteOperation("打席の更新", blocking: "ZPLATEAPPEARANCE") {
            try $0.games.updatePlateAppearance(
                id: "pa-game1", batterName: "変更後", resultType: .out, resultDetail: .k,
                inning: 9, rbi: 4
            )
        },
        WriteOperation("投球の更新", blocking: "ZPITCHINGAPPEARANCE") {
            try $0.games.updatePitchingAppearance(
                id: "pitch-game1", pitcherName: "変更後", outsPitched: 9, runs: 9, earnedRuns: 9,
                hitsAllowed: 9, walks: 9, strikeouts: 9, homeRunsAllowed: 9
            )
        },
        WriteOperation("試合の削除", blocking: "ZGAME") { try $0.games.deleteGame(id: "game1") },
        WriteOperation("試合の削除", blocking: "ZINNINGSCORE") {
            try $0.games.deleteGame(id: "game1")
        },
        WriteOperation("打席の削除", blocking: "ZPLATEAPPEARANCE") {
            try $0.games.deletePlateAppearance(id: "pa-game1")
        },
        WriteOperation("投球の削除", blocking: "ZPITCHINGAPPEARANCE") {
            try $0.games.deletePitchingAppearance(id: "pitch-game1")
        },
        WriteOperation("選手の追加", blocking: "ZPLAYER") {
            try $0.players.createPlayer(name: "新人", myTeamId: "team")
        },
        WriteOperation("選手の改名", blocking: "ZPLAYER") {
            try $0.players.renamePlayer(id: "player1", name: "変更後", myTeamId: "team")
        },
        WriteOperation("選手の改名", blocking: "ZPITCHINGAPPEARANCE") {
            try $0.players.renamePlayer(id: "player1", name: "変更後", myTeamId: "team")
        },
        WriteOperation("選手の削除", blocking: "ZPLAYER") {
            try $0.players.deletePlayer(id: "player1")
        },
        WriteOperation("デフォルト選手の変更", blocking: "ZPLAYER") {
            try $0.players.setDefaultPlayer(id: "player2", myTeamId: "team")
        },
        WriteOperation("チームの作成", blocking: "ZMYTEAM") {
            try $0.teams.createMyTeam(name: "新チーム", isDefault: true)
        },
        WriteOperation("デフォルトチームの変更", blocking: "ZMYTEAM") {
            try $0.teams.setDefaultMyTeam(id: "other")
        },
        WriteOperation("チームの改名", blocking: "ZMYTEAM") {
            try $0.teams.renameMyTeam(id: "team", name: "変更後")
        },
        WriteOperation("チームの削除", blocking: "ZGAME") { try $0.deleteTeam() },
        WriteOperation("チームの削除", blocking: "ZPLATEAPPEARANCE") { try $0.deleteTeam() },
        WriteOperation("チームの削除", blocking: "ZPITCHINGAPPEARANCE") { try $0.deleteTeam() },
        WriteOperation("チームの削除", blocking: "ZINNINGSCORE") { try $0.deleteTeam() },
        WriteOperation("チームの削除", blocking: "ZPLAYER") { try $0.deleteTeam() },
        WriteOperation("チームの削除", blocking: "ZMYTEAM") { try $0.deleteTeam() },
    ]

    @Test("データは操作前と同じで、あとから保存が走っても変わらない", arguments: operations)
    func failedWriteLeavesDataUntouched(operation: WriteOperation) throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let before = try fixture.snapshot()

        try fixture.block(operation.blockedTable)
        #expect(throws: (any Error).self) { try operation.run(fixture) }

        #expect(try fixture.snapshot() == before)
        #expect(!fixture.context.hasChanges)

        try fixture.unblock(operation.blockedTable)
        // 自動保存に相当する。戻し残しがあれば、ここで書き込まれてしまう。
        try fixture.context.save()
        #expect(try fixture.storedSnapshot() == before)
    }

    @Test("原因が無くなれば、同じ操作をやり直して成功する", arguments: operations)
    func retrySucceeds(operation: WriteOperation) throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let before = try fixture.snapshot()

        try fixture.block(operation.blockedTable)
        #expect(throws: (any Error).self) { try operation.run(fixture) }
        try fixture.unblock(operation.blockedTable)
        try operation.run(fixture)

        let stored = try fixture.storedSnapshot()
        #expect(stored != before)
        #expect(try fixture.snapshot() == stored)
    }

    struct StoreOperation: CustomTestStringConvertible, Sendable {
        let testDescription: String
        let blockedTable: String
        let isDeletion: Bool
        let run: @MainActor @Sendable (AppStore) throws -> Void

        init(
            _ description: String,
            blocking table: String,
            isDeletion: Bool = false,
            run: @escaping @MainActor @Sendable (AppStore) throws -> Void
        ) {
            self.testDescription = description
            self.blockedTable = table
            self.isDeletion = isDeletion
            self.run = run
        }
    }

    /// 画面から呼べる、変更を伴う操作のすべて。
    nonisolated static let storeOperations: [StoreOperation] = [
        StoreOperation("試合の作成", blocking: "ZGAME") {
            try $0.createGame(
                id: "draft", date: Date(), myTeamId: "team", awayTeamName: "新しい相手",
                location: nil, innings: 1, homeScore: 0, awayScore: 0, isMyTeamHome: true,
                inningRuns: nil
            )
        },
        StoreOperation("試合の更新", blocking: "ZGAME") {
            try $0.updateGame(
                gameId: "game1", date: Date(), myTeamId: "team", awayTeamName: "変更後",
                location: nil, innings: 1, homeScore: 9, awayScore: 9, isMyTeamHome: true,
                inningRuns: nil
            )
        },
        StoreOperation("打席の追加", blocking: "ZPLATEAPPEARANCE") {
            try $0.addPlateAppearance(
                gameId: "game1", batterName: "田中", resultType: .hit, resultDetail: .single,
                inning: 1, rbi: 0
            )
        },
        StoreOperation("打席の更新", blocking: "ZPLATEAPPEARANCE") {
            try $0.updatePlateAppearance(
                id: "pa-game1", batterName: "変更後", resultType: .out, resultDetail: .k,
                inning: 9, rbi: 4
            )
        },
        StoreOperation("投球の追加", blocking: "ZPITCHINGAPPEARANCE") {
            try $0.addPitchingAppearance(
                gameId: "game1", pitcherName: "田中", outsPitched: 3, runs: 0, earnedRuns: 0,
                hitsAllowed: 0, walks: 0, strikeouts: 0, homeRunsAllowed: 0
            )
        },
        StoreOperation("投球の更新", blocking: "ZPITCHINGAPPEARANCE") {
            try $0.updatePitchingAppearance(
                id: "pitch-game1", pitcherName: "変更後", outsPitched: 9, runs: 9, earnedRuns: 9,
                hitsAllowed: 9, walks: 9, strikeouts: 9, homeRunsAllowed: 9
            )
        },
        StoreOperation("選手の追加", blocking: "ZPLAYER") {
            try $0.createPlayer(name: "新人", myTeamId: "team")
        },
        StoreOperation("選手の改名", blocking: "ZPLAYER") {
            try $0.renamePlayer(id: "player1", name: "変更後", myTeamId: "team")
        },
        StoreOperation("デフォルト選手の変更", blocking: "ZPLAYER") {
            try $0.setDefaultPlayer(id: "player2", myTeamId: "team")
        },
        StoreOperation("チームの作成", blocking: "ZMYTEAM") {
            try $0.createMyTeam(name: "新チーム")
        },
        StoreOperation("チームの改名", blocking: "ZMYTEAM") {
            try $0.renameMyTeam(id: "team", name: "変更後")
        },
        StoreOperation("デフォルトチームの変更", blocking: "ZMYTEAM") {
            try $0.setDefaultMyTeam(id: "other")
        },
        StoreOperation("試合の削除", blocking: "ZGAME", isDeletion: true) {
            try $0.deleteGame(id: "game1")
        },
        StoreOperation("打席の削除", blocking: "ZPLATEAPPEARANCE", isDeletion: true) {
            try $0.deletePlateAppearance(id: "pa-game1")
        },
        StoreOperation("投球の削除", blocking: "ZPITCHINGAPPEARANCE", isDeletion: true) {
            try $0.deletePitchingAppearance(id: "pitch-game1")
        },
        StoreOperation("選手の削除", blocking: "ZPLAYER", isDeletion: true) {
            try $0.deletePlayer(id: "player1")
        },
        StoreOperation("チームの削除", blocking: "ZMYTEAM", isDeletion: true) {
            try $0.deleteMyTeam(id: "team")
        },
    ]

    @Test("画面から呼ぶ操作はどれも、保存か削除に合った理由を投げ、やり直すと成功する", arguments: storeOperations)
    func storeReportsFailureAndRetrySucceeds(operation: StoreOperation) throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()
        let before = try fixture.storedSnapshot()
        let reason = operation.isDeletion ? L10n.deleteFailed : L10n.saveFailed

        try fixture.block(operation.blockedTable)
        #expect(throws: AppError.database(String(localized: reason))) { try operation.run(store) }
        #expect(try fixture.storedSnapshot() == before)

        try fixture.unblock(operation.blockedTable)
        try operation.run(store)
        #expect(try fixture.storedSnapshot() != before)
    }

    @Test("読み込みに失敗したら理由を投げ、読み込み済みにはしない")
    func failedLoadIsReported() throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)

        try fixture.hide("ZGAME")

        #expect(throws: AppError.database(String(localized: L10n.loadFailed))) { try store.load() }
        #expect(!store.isLoaded)
    }

    @Test("チームの削除に失敗しても、画面が持つ試合・選手・チームはそのまま使える")
    func storeKeepsRecordsAfterFailedTeamDeletion() throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()

        try fixture.block("ZMYTEAM")
        #expect(throws: AppError.database(String(localized: L10n.deleteFailed))) {
            try store.deleteMyTeam(id: "team")
        }

        #expect(store.myTeams.map(\.name) == ["自チーム", "別チーム"])
        #expect(Set(store.games.map(\.awayTeamName)) == ["相手1", "相手2", "相手3"])
        #expect(Set(store.players.map(\.name)) == ["田中", "佐藤", "鈴木"])
        #expect(store.plateAppearances.map(\.batterName) == ["田中", "田中", "田中"])
        #expect(store.inningRuns(gameId: "game1", isHome: true) == [3])
    }

    @Test("更新に失敗したら、画面が持つ値も操作前に戻る")
    func storeShowsOriginalValuesAfterFailedUpdate() throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()

        try fixture.block("ZMYTEAM")
        #expect(throws: AppError.self) { try store.renameMyTeam(id: "team", name: "変更後") }
        try fixture.unblock("ZMYTEAM")
        try fixture.block("ZPLAYER")
        #expect(throws: AppError.self) {
            try store.renamePlayer(id: "player1", name: "変更後", myTeamId: "team")
        }
        try fixture.unblock("ZPLAYER")
        try fixture.block("ZGAME")
        #expect(throws: AppError.self) { try updateGame(in: store) }

        #expect(store.myTeams.map(\.name) == ["自チーム", "別チーム"])
        #expect(Set(store.players.map(\.name)) == ["田中", "佐藤", "鈴木"])
        #expect(store.plateAppearances.map(\.batterName) == ["田中", "田中", "田中"])
        #expect(store.game(id: "game1")?.homeScore == 3)
        #expect(store.inningRuns(gameId: "game1", isHome: true) == [3])
    }

    @Test(
        "試合の作成は、試合と得点のどちらで失敗しても何も残さず、やり直すと1件だけ作られる",
        arguments: ["ZGAME", "ZINNINGSCORE"]
    )
    func retryingGameCreationStoresOnce(blockedTable: String) throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()
        let before = try fixture.storedSnapshot()

        try fixture.block(blockedTable)
        #expect(throws: AppError.database(String(localized: L10n.saveFailed))) {
            try createGame(in: store)
        }
        #expect(store.games.count == 3)
        #expect(try fixture.storedSnapshot() == before)

        try fixture.unblock(blockedTable)
        try createGame(in: store)
        #expect(store.games.count == 4)
        #expect(store.game(id: "draft")?.homeScore == 3)
        #expect(store.inningRuns(gameId: "draft", isHome: true) == [1, 2])
        #expect(store.inningRuns(gameId: "draft", isHome: false) == [0, 4])

        let stored = try fixture.makeFreshContext()
        #expect(try stored.fetchCount(FetchDescriptor<Game>()) == 4)
        #expect(try stored.fetchCount(FetchDescriptor<InningScore>()) == 10)
    }

    @Test("試合の編集で得点の保存に失敗したら、試合の情報も操作前のまま残る")
    func failedInningScoresKeepGameUntouched() throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()

        try fixture.block("ZINNINGSCORE")
        #expect(throws: AppError.self) { try updateGame(in: store) }
        #expect(store.game(id: "game1")?.awayTeamName == "相手1")
        #expect(store.inningRuns(gameId: "game1", isHome: true) == [3])

        try fixture.unblock("ZINNINGSCORE")
        try updateGame(in: store)
        #expect(store.game(id: "game1")?.awayTeamName == "変更後")
        #expect(store.game(id: "game1")?.homeScore == 9)
        #expect(store.inningRuns(gameId: "game1", isHome: true) == [9])
    }

    @Test("試合の削除に失敗しても、画面が持つ試合と記録は消えずに使える")
    func storeKeepsRecordsAfterFailedGameDeletion() throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()

        try fixture.block("ZGAME")
        #expect(throws: AppError.database(String(localized: L10n.deleteFailed))) {
            try store.deleteGame(id: "game1")
        }
        #expect(store.game(id: "game1")?.awayTeamName == "相手1")
        #expect(store.plateAppearances(gameId: "game1").map(\.batterName) == ["田中"])
        #expect(store.pitchingAppearances(gameId: "game1").map(\.pitcherName) == ["田中"])
        #expect(store.inningRuns(gameId: "game1", isHome: true) == [3])

        try fixture.unblock("ZGAME")
        try store.deleteGame(id: "game1")
        #expect(store.game(id: "game1") == nil)
        #expect(store.plateAppearances(gameId: "game1").isEmpty)
    }

    @Test("画面に出す理由は、失敗のときだけ入り、次に成功すると消える")
    func failureMessageClearsAfterSuccess() throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()

        try fixture.block("ZMYTEAM")
        var message = failureMessage { try store.setDefaultMyTeam(id: "other") }
        #expect(message.map { String(localized: $0) } == String(localized: L10n.saveFailed))

        try fixture.unblock("ZMYTEAM")
        message = failureMessage { try store.setDefaultMyTeam(id: "other") }
        #expect(message == nil)
        #expect(store.defaultMyTeam?.id == "other")
    }

    @Test("入力の誤りは、保存の失敗ではなく、その理由をそのまま伝える")
    func validationReasonIsKept() throws {
        let fixture = try Fixture()
        defer { fixture.removeFiles() }
        let store = AppStore(context: fixture.context)
        try store.load()

        #expect(throws: AppError.validation("同じ名前の選手が登録されています")) {
            try store.createPlayer(name: "田中", myTeamId: "team")
        }
    }

    @Test("失敗の文言は、アプリで選んだ言語で出る")
    func failureTextFollowsLanguage() {
        let original = L10nLanguage.shared.overrideLocale
        defer { L10nLanguage.shared.overrideLocale = original }

        L10nLanguage.shared.overrideLocale = Locale(identifier: "ja")
        #expect(String(localized: L10n.saveFailed).hasPrefix("保存できませんでした"))
        #expect(String(localized: L10n.deleteFailed).hasPrefix("削除できませんでした"))
        #expect(String(localized: L10n.loadFailed).hasPrefix("記録を読み込めませんでした"))

        L10nLanguage.shared.overrideLocale = Locale(identifier: "en")
        #expect(String(localized: L10n.saveFailed).hasPrefix("Couldn't save"))
        #expect(String(localized: L10n.deleteFailed).hasPrefix("Couldn't delete"))
        #expect(String(localized: L10n.loadFailed).hasPrefix("Couldn't load"))
    }

    private func createGame(in store: AppStore) throws {
        try store.createGame(
            id: "draft", date: Date(), myTeamId: "team", awayTeamName: "新しい相手", location: nil,
            innings: 2, homeScore: 3, awayScore: 4, isMyTeamHome: true,
            inningRuns: (home: [1, 2], away: [0, 4])
        )
    }

    private func updateGame(in store: AppStore) throws {
        try store.updateGame(
            gameId: "game1", date: Date(), myTeamId: "team", awayTeamName: "変更後", location: nil,
            innings: 1, homeScore: 9, awayScore: 9, isMyTeamHome: true,
            inningRuns: (home: [9], away: [9])
        )
    }

}

/// 試合3件（うち1件は別チーム）と、それぞれの打席・投球・得点を持つファイル上のストア。
@MainActor
struct Fixture {
    private static let schema = Schema([
        MyTeam.self, Player.self, Game.self, InningScore.self,
        PlateAppearance.self, PitchingAppearance.self,
    ])

    let context: ModelContext
    var games: GameRepository { GameRepository(context: context) }
    var players: PlayerRepository { PlayerRepository(context: context) }
    var teams: MyTeamRepository { MyTeamRepository(context: context) }

    private let directory: URL
    private var storeURL: URL { directory.appending(path: "test.store") }

    init() throws {
        directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        context = try Self.makeContext(at: directory.appending(path: "test.store"))
        // 自動保存が割り込むと、どの保存が失敗したのか分からなくなる。
        context.autosaveEnabled = false
        try seed()
    }

    func removeFiles() {
        try? FileManager.default.removeItem(at: directory)
    }

    func deleteTeam() throws {
        try teams.deleteMyTeam(id: "team", gameRepository: games, playerRepository: players)
    }

    /// 読み取りは通し、書き込みだけを失敗させる。`RAISE(ABORT)` は制約違反として
    /// SwiftData に吸収され失敗にならないため、存在しない表を参照させる。
    func block(_ table: String) throws {
        for event in ["INSERT", "UPDATE", "DELETE"] {
            try execute(
                """
                CREATE TRIGGER block_\(event) BEFORE \(event) ON \(table)
                BEGIN INSERT INTO missing_table VALUES (1); END
                """
            )
        }
    }

    func unblock(_ table: String) throws {
        for event in ["INSERT", "UPDATE", "DELETE"] {
            try execute("DROP TRIGGER block_\(event)")
        }
    }

    /// 読み取りも失敗させる。
    func hide(_ table: String) throws {
        try execute("ALTER TABLE \(table) RENAME TO HIDDEN")
    }

    func makeFreshContext() throws -> ModelContext {
        try Self.makeContext(at: storeURL)
    }

    func snapshot() throws -> [String] {
        try Self.snapshot(of: context)
    }

    func storedSnapshot() throws -> [String] {
        try Self.snapshot(of: makeFreshContext())
    }

    private static func makeContext(at url: URL) throws -> ModelContext {
        let configuration = ModelConfiguration(schema: schema, url: url)
        return ModelContext(try ModelContainer(for: schema, configurations: configuration))
    }

    private static func snapshot(of context: ModelContext) throws -> [String] {
        let teams = try context.fetch(FetchDescriptor<MyTeam>()).map {
            "team \($0.id) \($0.name) \($0.isDefault) \($0.displayOrder) \($0.updatedAt.timeIntervalSince1970)"
        }
        let players = try context.fetch(FetchDescriptor<Player>()).map {
            "player \($0.id) \($0.name) \($0.myTeamId) \($0.isDefault) \($0.displayOrder)"
        }
        let games = try context.fetch(FetchDescriptor<Game>()).map {
            "game \($0.id) \($0.date.timeIntervalSince1970) \($0.myTeamId) \($0.awayTeamName) "
                + "\($0.homeScore ?? -1) \($0.awayScore ?? -1) \($0.isMyTeamHome)"
        }
        let innings = try context.fetch(FetchDescriptor<InningScore>()).map {
            "inning \($0.id) \($0.gameId) \($0.inning) \($0.isHome) \($0.runs)"
        }
        let plateAppearances = try context.fetch(FetchDescriptor<PlateAppearance>()).map {
            "pa \($0.id) \($0.gameId) \($0.batterName) \($0.inning ?? -1) "
                + "\($0.resultDetailRaw) \($0.rbi ?? -1)"
        }
        let pitching = try context.fetch(FetchDescriptor<PitchingAppearance>()).map {
            "pitch \($0.id) \($0.gameId) \($0.pitcherName) \($0.outsPitched) \($0.runs)"
        }
        return (teams + players + games + innings + plateAppearances + pitching).sorted()
    }

    private func seed() throws {
        let day = Date(timeIntervalSince1970: 1_700_000_000)
        context.insert(MyTeam(id: "team", name: "自チーム", isDefault: true, updatedAt: day))
        context.insert(MyTeam(id: "other", name: "別チーム", displayOrder: 1, updatedAt: day))
        context.insert(Player(id: "player1", name: "田中", myTeamId: "team", isDefault: true))
        context.insert(Player(id: "player2", name: "佐藤", myTeamId: "team", displayOrder: 1))
        context.insert(Player(id: "player3", name: "鈴木", myTeamId: "other", isDefault: true))

        for (number, teamId) in [(1, "team"), (2, "team"), (3, "other")] {
            let gameId = "game\(number)"
            context.insert(
                Game(
                    id: gameId, date: day, myTeamId: teamId, awayTeamName: "相手\(number)",
                    homeScore: 3, awayScore: 1
                )
            )
            context.insert(
                InningScore(id: "home-\(gameId)", gameId: gameId, inning: 1, isHome: true, runs: 3)
            )
            context.insert(
                InningScore(id: "away-\(gameId)", gameId: gameId, inning: 1, isHome: false, runs: 1)
            )
            context.insert(
                PlateAppearance(
                    id: "pa-\(gameId)", gameId: gameId, batterName: "田中", inning: 1,
                    resultType: .hit, resultDetail: .single, rbi: 1
                )
            )
            context.insert(
                PitchingAppearance(
                    id: "pitch-\(gameId)", gameId: gameId, pitcherName: "田中", outsPitched: 3
                )
            )
        }
        try context.save()
    }

    private func execute(_ sql: String) throws {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        try #require(sqlite3_open(storeURL.path, &database) == SQLITE_OK)
        try #require(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK)
    }
}
