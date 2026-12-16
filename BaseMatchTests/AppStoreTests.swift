import Foundation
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

    @Test("最後に記録した打席のイニングを返す。回の大きさや追加順では決めない")
    func lastInningFollowsCreatedAt() throws {
        let context = try makeInMemoryContext()
        insert(context, gameId: "g1", inning: 5, minutesLater: 1)
        insert(context, gameId: "g1", inning: 3, minutesLater: 3)
        insert(context, gameId: "g1", inning: 7, minutesLater: 2)
        try context.save()
        let store = AppStore(context: context)
        store.load()

        #expect(store.lastRecordedInning(gameId: "g1") == 3)
    }

    @Test("ほかの試合の打席は見ない")
    func lastInningIgnoresOtherGames() throws {
        let context = try makeInMemoryContext()
        insert(context, gameId: "g1", inning: 2, minutesLater: 1)
        insert(context, gameId: "g2", inning: 6, minutesLater: 2)
        try context.save()
        let store = AppStore(context: context)
        store.load()

        #expect(store.lastRecordedInning(gameId: "g1") == 2)
        #expect(store.lastRecordedInning(gameId: "g3") == nil)
    }

    @Test("打席の保存に失敗したら nil を返し、保存し直しても二重にならない状態へ戻す")
    func failedSaveLeavesNothingPending() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "test.store")
        let gameId = try makeStoredGame(at: url)

        let readOnly = ModelConfiguration(schema: Self.schema, url: url, allowsSave: false)
        let context = ModelContext(
            try ModelContainer(for: Self.schema, configurations: readOnly)
        )
        let store = AppStore(context: context)
        store.load()

        let saved = store.addPlateAppearance(
            gameId: gameId,
            batterName: "田中",
            resultType: .hit,
            resultDetail: .single,
            inning: 1,
            rbi: 0
        )

        #expect(saved == nil)
        #expect(store.errorMessage != nil)
        #expect(try context.fetch(FetchDescriptor<PlateAppearance>()).isEmpty)
    }

    private func makeStoredGame(at url: URL) throws -> String {
        let configuration = ModelConfiguration(schema: Self.schema, url: url)
        let context = ModelContext(
            try ModelContainer(for: Self.schema, configurations: configuration)
        )
        let game = Game(date: Date(), myTeamId: "t1", awayTeamName: "相手")
        context.insert(game)
        try context.save()
        return game.id
    }
}
