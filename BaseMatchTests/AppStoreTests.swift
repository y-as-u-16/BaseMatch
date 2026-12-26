import Foundation
import SQLite3
import SwiftData
import Testing

@testable import BaseMatch

@Suite("AppStore の打席記録")
@MainActor
struct AppStorePlateAppearanceTests {
    private static let schema = Schema([
        MyTeam.self, Player.self, Game.self, InningScore.self,
        PlateAppearance.self, PitchingAppearance.self,
    ])

    private func makeInMemoryContext() throws -> ModelContext {
        let configuration = ModelConfiguration(schema: Self.schema, isStoredInMemoryOnly: true)
        return ModelContext(try ModelContainer(for: Self.schema, configurations: configuration))
    }

    private func insert(
        _ context: ModelContext, gameId: String, inning: Int?, minutesLater: Double
    ) {
        context.insert(
            PlateAppearance(
                gameId: gameId,
                batterName: "田中",
                inning: inning,
                resultType: .hit,
                resultDetail: .single,
                createdAt: Date(timeIntervalSince1970: minutesLater * 60)
            )
        )
    }

    @Test("一覧の行に出す自チーム名は、チームが2つ以上のときだけ返す")
    func rowTeamNameOnlyWithSeveralTeams() throws {
        let context = try makeInMemoryContext()
        let east = MyTeam(name: "イースト")
        let game = Game(date: Date(timeIntervalSince1970: 0), myTeamId: east.id, awayTeamName: "相手")
        context.insert(east)
        context.insert(game)
        try context.save()
        let store = AppStore(context: context)
        try store.load()
        #expect(store.rowTeamName(for: game) == nil)

        context.insert(MyTeam(name: "ウエスト"))
        try context.save()
        try store.load()
        #expect(store.rowTeamName(for: game) == "イースト")
    }

    @Test("最後に記録した打席のイニングを返す。回の大きさや追加順では決めない")
    func lastInningFollowsCreatedAt() throws {
        let context = try makeInMemoryContext()
        insert(context, gameId: "g1", inning: 5, minutesLater: 1)
        insert(context, gameId: "g1", inning: 3, minutesLater: 3)
        insert(context, gameId: "g1", inning: 7, minutesLater: 2)
        try context.save()
        let store = AppStore(context: context)
        try store.load()

        #expect(store.lastRecordedInning(gameId: "g1") == 3)
    }

    @Test("打席は回の順に並び、同じ回は入力順、回が未入力のものは最後")
    func plateAppearancesAreOrderedByInning() throws {
        let context = try makeInMemoryContext()
        insert(context, gameId: "g1", inning: 5, minutesLater: 1)
        insert(context, gameId: "g1", inning: nil, minutesLater: 2)
        insert(context, gameId: "g1", inning: 3, minutesLater: 4)
        insert(context, gameId: "g1", inning: 3, minutesLater: 3)
        try context.save()
        let store = AppStore(context: context)
        try store.load()

        let ordered = store.plateAppearances(gameId: "g1")

        #expect(ordered.map(\.inning) == [3, 3, 5, nil])
        #expect(ordered.prefix(2).map(\.createdAt) == [
            Date(timeIntervalSince1970: 3 * 60), Date(timeIntervalSince1970: 4 * 60),
        ])
    }

    @Test("ほかの試合の打席は見ない")
    func lastInningIgnoresOtherGames() throws {
        let context = try makeInMemoryContext()
        insert(context, gameId: "g1", inning: 2, minutesLater: 1)
        insert(context, gameId: "g2", inning: 6, minutesLater: 2)
        try context.save()
        let store = AppStore(context: context)
        try store.load()

        #expect(store.lastRecordedInning(gameId: "g1") == 2)
        #expect(store.lastRecordedInning(gameId: "g3") == nil)
    }

    @Test("打席の保存に失敗したら理由を投げ、やり直しても1件だけ保存される")
    func retryAfterFailedSaveStoresOnce() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "test.store")
        let context = try makeContext(storedAt: url)
        let game = Game(date: Date(), myTeamId: "t1", awayTeamName: "相手")
        context.insert(game)
        try context.save()
        let store = AppStore(context: context)
        try store.load()

        // 表が無い状態にして、保存を確実に失敗させる。
        try execute("ALTER TABLE ZPLATEAPPEARANCE RENAME TO HIDDEN", at: url)
        let failure = #expect(throws: AppError.self) {
            try addPlateAppearance(to: store, gameId: game.id)
        }
        try execute("ALTER TABLE HIDDEN RENAME TO ZPLATEAPPEARANCE", at: url)

        #expect(failure == .database(String(localized: L10n.saveFailed)))

        try addPlateAppearance(to: store, gameId: game.id)

        #expect(store.plateAppearances.count == 1)
        let stored = try makeContext(storedAt: url).fetch(FetchDescriptor<PlateAppearance>())
        #expect(stored.count == 1)
    }

    private func addPlateAppearance(to store: AppStore, gameId: String) throws {
        try store.addPlateAppearance(
            gameId: gameId,
            batterName: "田中",
            resultType: .hit,
            resultDetail: .single,
            inning: 1,
            rbi: 0
        )
    }

    private func makeContext(storedAt url: URL) throws -> ModelContext {
        let configuration = ModelConfiguration(schema: Self.schema, url: url)
        return ModelContext(try ModelContainer(for: Self.schema, configurations: configuration))
    }

    private func execute(_ sql: String, at url: URL) throws {
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        try #require(sqlite3_open(url.path, &database) == SQLITE_OK)
        try #require(sqlite3_exec(database, sql, nil, nil, nil) == SQLITE_OK)
    }
}
