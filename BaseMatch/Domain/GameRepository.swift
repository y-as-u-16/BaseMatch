import Foundation
import SwiftData

@MainActor
struct GameRepository {
    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    func games() throws -> [Game] {
        try context.fetch(FetchDescriptor<Game>())
    }

    func plateAppearances() throws -> [PlateAppearance] {
        try context.fetch(FetchDescriptor<PlateAppearance>())
    }

    func pitchingAppearances() throws -> [PitchingAppearance] {
        try context.fetch(FetchDescriptor<PitchingAppearance>())
    }

    func game(id: String) throws -> Game? {
        var descriptor = FetchDescriptor<Game>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// 作成済みの `id` を渡すと、新しく作らずその試合を返す。作成ボタンの連打で
    /// 二重登録しないよう、入力画面ごとに決めた `id` を渡す。
    @discardableResult
    func createGame(
        id: String = UUID().uuidString,
        date: Date,
        myTeamId: String,
        awayTeamName: String,
        location: String? = nil,
        innings: Int? = nil,
        homeScore: Int = 0,
        awayScore: Int = 0,
        isMyTeamHome: Bool = true,
        inningRuns: (home: [Int], away: [Int])? = nil
    ) throws -> Game {
        try validateGame(
            myTeamId: myTeamId,
            awayTeamName: awayTeamName,
            innings: innings,
            homeScore: homeScore,
            awayScore: awayScore,
            inningRuns: inningRuns
        )

        if let created = try game(id: id) { return created }

        let game = Game(
            id: id,
            date: date,
            location: location?.normalizedOptional,
            myTeamId: myTeamId,
            awayTeamName: awayTeamName.trimmed,
            homeScore: homeScore,
            awayScore: awayScore,
            innings: innings,
            isMyTeamHome: isMyTeamHome
        )
        try context.saveOrRollback {
            context.insert(game)
            if let inningRuns { try replaceInningScoresWithoutSaving(inningRuns, of: game) }
        }
        return game
    }

    @discardableResult
    func updateGame(
        gameId: String,
        date: Date,
        myTeamId: String,
        awayTeamName: String,
        location: String? = nil,
        innings: Int? = nil,
        homeScore: Int,
        awayScore: Int,
        isMyTeamHome: Bool,
        inningRuns: (home: [Int], away: [Int])? = nil
    ) throws -> Game {
        try validateGame(
            myTeamId: myTeamId,
            awayTeamName: awayTeamName,
            innings: innings,
            homeScore: homeScore,
            awayScore: awayScore,
            inningRuns: inningRuns
        )

        guard let game = try game(id: gameId) else {
            throw AppError.notFound("試合が見つかりません")
        }

        try context.saveOrRollback {
            game.date = date
            game.location = location?.normalizedOptional
            game.myTeamId = myTeamId
            game.awayTeamName = awayTeamName.trimmed
            game.innings = innings
            game.homeScore = homeScore
            game.awayScore = awayScore
            game.isMyTeamHome = isMyTeamHome
            if let inningRuns { try replaceInningScoresWithoutSaving(inningRuns, of: game) }
        }
        return game
    }

    @discardableResult
    func addPlateAppearance(
        gameId: String,
        batterName: String,
        resultType: PlateAppearanceResultType,
        resultDetail: PlateAppearanceResultDetail,
        inning: Int? = nil,
        rbi: Int? = nil
    ) throws -> PlateAppearance {
        guard !gameId.trimmed.isEmpty else {
            throw AppError.validation("試合が指定されていません")
        }
        try validatePlateAppearance(batterName: batterName, inning: inning, rbi: rbi)
        guard try game(id: gameId) != nil else {
            throw AppError.notFound("試合が見つかりません")
        }

        let appearance = PlateAppearance(
            gameId: gameId,
            batterName: batterName.trimmed,
            inning: inning,
            resultType: resultType,
            resultDetail: resultDetail,
            rbi: rbi
        )
        try context.saveOrRollback { context.insert(appearance) }
        return appearance
    }

    @discardableResult
    func addPitchingAppearance(
        gameId: String,
        pitcherName: String,
        outsPitched: Int,
        runs: Int,
        earnedRuns: Int,
        hitsAllowed: Int,
        walks: Int,
        strikeouts: Int,
        homeRunsAllowed: Int
    ) throws -> PitchingAppearance {
        guard !gameId.trimmed.isEmpty else {
            throw AppError.validation("試合が指定されていません")
        }
        try validatePitchingAppearance(
            pitcherName: pitcherName, outsPitched: outsPitched, runs: runs,
            earnedRuns: earnedRuns, hitsAllowed: hitsAllowed, walks: walks,
            strikeouts: strikeouts, homeRunsAllowed: homeRunsAllowed
        )
        guard try game(id: gameId) != nil else {
            throw AppError.notFound("試合が見つかりません")
        }

        let appearance = PitchingAppearance(
            gameId: gameId,
            pitcherName: pitcherName.trimmed,
            outsPitched: outsPitched,
            runs: runs,
            earnedRuns: earnedRuns,
            hitsAllowed: hitsAllowed,
            walks: walks,
            strikeouts: strikeouts,
            homeRunsAllowed: homeRunsAllowed
        )
        try context.saveOrRollback { context.insert(appearance) }
        return appearance
    }

    func allInningScores() throws -> [InningScore] {
        try context.fetch(FetchDescriptor<InningScore>())
    }

    func inningScores(gameId: String) throws -> [InningScore] {
        let descriptor = FetchDescriptor<InningScore>(
            predicate: #Predicate { $0.gameId == gameId },
            sortBy: [SortDescriptor(\.inning)]
        )
        return try context.fetch(descriptor)
    }

    /// 差分更新にすると入力欄の増減と噛み合わず状態が崩れるため、都度消して入れ直す。
    /// 保存は呼び出し側が `saveOrRollback` で試合とまとめて行う。
    private func replaceInningScoresWithoutSaving(
        _ inningRuns: (home: [Int], away: [Int]),
        of game: Game
    ) throws {
        let gameId = game.id
        try context.deleteOnSave(InningScore.self, where: #Predicate { $0.gameId == gameId })

        for (runsByInning, isHome) in [(inningRuns.home, true), (inningRuns.away, false)] {
            for (index, runs) in runsByInning.enumerated() {
                context.insert(
                    InningScore(gameId: gameId, inning: index + 1, isHome: isHome, runs: runs)
                )
            }
        }

        // 合計は必ずイニング別から導く。二重管理を避けるため手入力は受け付けない。
        game.homeScore = inningRuns.home.reduce(0, +)
        game.awayScore = inningRuns.away.reduce(0, +)
    }

    func updatePlateAppearance(
        id: String,
        batterName: String,
        resultType: PlateAppearanceResultType,
        resultDetail: PlateAppearanceResultDetail,
        inning: Int?,
        rbi: Int?
    ) throws {
        try validatePlateAppearance(batterName: batterName, inning: inning, rbi: rbi)

        var descriptor = FetchDescriptor<PlateAppearance>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        guard let record = try context.fetch(descriptor).first else {
            throw AppError.notFound("打席記録が見つかりません")
        }

        try context.saveOrRollback {
            record.batterName = batterName.trimmed
            record.resultType = resultType
            record.resultDetail = resultDetail
            record.inning = inning
            record.rbi = rbi
        }
    }

    func updatePitchingAppearance(
        id: String,
        pitcherName: String,
        outsPitched: Int,
        runs: Int,
        earnedRuns: Int,
        hitsAllowed: Int,
        walks: Int,
        strikeouts: Int,
        homeRunsAllowed: Int
    ) throws {
        try validatePitchingAppearance(
            pitcherName: pitcherName,
            outsPitched: outsPitched,
            runs: runs,
            earnedRuns: earnedRuns,
            hitsAllowed: hitsAllowed,
            walks: walks,
            strikeouts: strikeouts,
            homeRunsAllowed: homeRunsAllowed
        )

        var descriptor = FetchDescriptor<PitchingAppearance>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        guard let record = try context.fetch(descriptor).first else {
            throw AppError.notFound("投球記録が見つかりません")
        }

        try context.saveOrRollback {
            record.pitcherName = pitcherName.trimmed
            record.outsPitched = outsPitched
            record.runs = runs
            record.earnedRuns = earnedRuns
            record.hitsAllowed = hitsAllowed
            record.walks = walks
            record.strikeouts = strikeouts
            record.homeRunsAllowed = homeRunsAllowed
        }
    }

    func deleteGame(id: String) throws {
        guard let game = try game(id: id) else { return }
        try context.saveOrRollback { try deleteWithoutSaving(game) }
    }

    /// 子レコードは `gameId` の手動外部キーで繋がっており `@Relationship` が無い。
    /// deleteRule を書く場所が無いため、ここで明示的に消す。
    /// 保存は呼び出し側が `saveOrRollback` でまとめて行う。
    func deleteWithoutSaving(_ game: Game) throws {
        let id = game.id
        try context.deleteOnSave(PlateAppearance.self, where: #Predicate { $0.gameId == id })
        try context.deleteOnSave(PitchingAppearance.self, where: #Predicate { $0.gameId == id })
        try context.deleteOnSave(InningScore.self, where: #Predicate { $0.gameId == id })
        context.delete(game)
    }

    func deletePlateAppearance(id: String) throws {
        try context.saveOrRollback {
            try context.deleteOnSave(PlateAppearance.self, where: #Predicate { $0.id == id })
        }
    }

    func deletePitchingAppearance(id: String) throws {
        try context.saveOrRollback {
            try context.deleteOnSave(PitchingAppearance.self, where: #Predicate { $0.id == id })
        }
    }

    private func validatePlateAppearance(
        batterName: String,
        inning: Int?,
        rbi: Int?
    ) throws {
        guard !batterName.trimmed.isEmpty else {
            throw AppError.validation("選手名を入力してください")
        }
        if let inning, inning <= 0 {
            throw AppError.validation("イニングは1以上で入力してください")
        }
        if let rbi, rbi < 0 {
            throw AppError.validation("打点は0以上で入力してください")
        }
    }

    private func validatePitchingAppearance(
        pitcherName: String,
        outsPitched: Int,
        runs: Int,
        earnedRuns: Int,
        hitsAllowed: Int,
        walks: Int,
        strikeouts: Int,
        homeRunsAllowed: Int
    ) throws {
        guard !pitcherName.trimmed.isEmpty else {
            throw AppError.validation("選手名を入力してください")
        }
        guard outsPitched > 0 else {
            throw AppError.validation("投球回は1アウト以上で入力してください")
        }
        for value in [runs, earnedRuns, hitsAllowed, walks, strikeouts, homeRunsAllowed]
        where value < 0 {
            throw AppError.validation("0以上の値を入力してください")
        }
    }

    private func validateGame(
        myTeamId: String,
        awayTeamName: String,
        innings: Int?,
        homeScore: Int,
        awayScore: Int,
        inningRuns: (home: [Int], away: [Int])?
    ) throws {
        guard !myTeamId.trimmed.isEmpty else {
            throw AppError.validation("自チームを選択してください")
        }
        guard !awayTeamName.trimmed.isEmpty else {
            throw AppError.validation("相手チーム名を入力してください")
        }
        if let innings, innings <= 0 {
            throw AppError.validation("イニング数は1以上で入力してください")
        }
        let runs = [homeScore, awayScore] + (inningRuns.map { $0.home + $0.away } ?? [])
        guard runs.allSatisfy({ $0 >= 0 }) else {
            throw AppError.validation("0以上の点数を入力してください")
        }
    }
}
