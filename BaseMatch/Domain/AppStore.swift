import Foundation
import SwiftData

/// 移行元の Riverpod StateNotifier（LocalGameStore / MyTeamStore）に相当する単一ストア。
/// SwiftData の @Query は View 単位になるため、集計や絞り込みを共有できるよう
/// 全レコードをメモリ上に保持する（ローカル完結・件数が小さい前提）。
@Observable
@MainActor
final class AppStore {
    private(set) var games: [Game] = []
    private(set) var plateAppearances: [PlateAppearance] = []
    private(set) var pitchingAppearances: [PitchingAppearance] = []
    private(set) var myTeams: [MyTeam] = []
    private(set) var players: [Player] = []
    private(set) var inningScores: [InningScore] = []
    private(set) var isLoaded = false
    var errorMessage: String?

    private let gameRepository: GameRepository
    private let myTeamRepository: MyTeamRepository
    private let playerRepository: PlayerRepository

    init(context: ModelContext) {
        self.gameRepository = GameRepository(context: context)
        self.myTeamRepository = MyTeamRepository(context: context)
        self.playerRepository = PlayerRepository(context: context)
    }

    /// 日付降順（移行元の gamesProvider と同じ並び）。
    var sortedGames: [Game] {
        games.sorted { $0.date > $1.date }
    }

    var myTeamById: [String: MyTeam] {
        Dictionary(uniqueKeysWithValues: myTeams.map { ($0.id, $0) })
    }

    var defaultMyTeam: MyTeam? {
        myTeams.first(\.isDefault)
    }

    func game(id: String) -> Game? {
        games.first { $0.id == id }
    }

    /// 試合の流れを追えるよう回の順に並べる。同じ回は入力順、回が未入力なら最後。
    func plateAppearances(gameId: String) -> [PlateAppearance] {
        plateAppearances
            .filter { $0.gameId == gameId }
            .sorted { ($0.inning ?? .max, $0.createdAt) < ($1.inning ?? .max, $1.createdAt) }
    }

    func lastRecordedInning(gameId: String) -> Int? {
        plateAppearances(gameId: gameId).max { $0.createdAt < $1.createdAt }?.inning
    }

    func pitchingAppearances(gameId: String) -> [PitchingAppearance] {
        pitchingAppearances.filter { $0.gameId == gameId }
    }

    func plateAppearance(id: String) -> PlateAppearance? {
        plateAppearances.first { $0.id == id }
    }

    func pitchingAppearance(id: String) -> PitchingAppearance? {
        pitchingAppearances.first { $0.id == id }
    }

    func teamName(for game: Game) -> String {
        myTeamById[game.myTeamId]?.name ?? String(localized: L10n.unknownMyTeamLabel)
    }

    /// 一覧の行に添える自チーム名。1チームだけなら分かりきっているため nil。
    func rowTeamName(for game: Game) -> String? {
        myTeams.count > 1 ? teamName(for: game) : nil
    }

    func load() {
        perform {
            try fetchAll()
            isLoaded = true
        }
    }

    private func fetchAll() throws {
        games = try gameRepository.games()
        plateAppearances = try gameRepository.plateAppearances()
        pitchingAppearances = try gameRepository.pitchingAppearances()
        myTeams = try myTeamRepository.myTeams()
        players = try playerRepository.allPlayers()
        inningScores = try gameRepository.allInningScores()
    }

    func inningScores(gameId: String) -> [InningScore] {
        inningScores.filter { $0.gameId == gameId }
    }

    /// 表・裏それぞれの得点を回順に並べた配列。無ければ空。
    func inningRuns(gameId: String, isHome: Bool) -> [Int] {
        inningScores(gameId: gameId)
            .filter { $0.isHome == isHome }
            .sorted { $0.inning < $1.inning }
            .map(\.runs)
    }

    func replaceInningScores(gameId: String, home: [Int], away: [Int]) {
        perform {
            try gameRepository.replaceInningScores(gameId: gameId, home: home, away: away)
            games = try gameRepository.games()
            inningScores = try gameRepository.allInningScores()
        }
    }

    func players(myTeamId: String) -> [Player] {
        players.filter { $0.myTeamId == myTeamId }
    }

    /// 記録入力の候補。名簿に載っている選手だけを出す。
    /// 削除した選手の記録は残るが、候補に出続けると消したつもりが伝わらない。
    func playerNameSuggestions(myTeamId: String?) -> [String] {
        guard let myTeamId else { return [] }
        return players(myTeamId: myTeamId).map(\.name)
    }

    func defaultPlayerName(myTeamId: String?) -> String? {
        guard let myTeamId else { return nil }
        return players(myTeamId: myTeamId).first { $0.isDefault }?.name
    }

    @discardableResult
    func createPlayer(name: String, myTeamId: String) -> Player? {
        perform {
            let player = try playerRepository.createPlayer(name: name, myTeamId: myTeamId)
            players = try playerRepository.allPlayers()
            return player
        }
    }

    func deletePlayer(id: String) {
        perform {
            try playerRepository.deletePlayer(id: id)
            players = try playerRepository.allPlayers()
        }
    }

    func renamePlayer(id: String, name: String, myTeamId: String) {
        perform {
            try playerRepository.renamePlayer(id: id, name: name, myTeamId: myTeamId)
            players = try playerRepository.allPlayers()
            plateAppearances = try gameRepository.plateAppearances()
            pitchingAppearances = try gameRepository.pitchingAppearances()
        }
    }

    func setDefaultPlayer(id: String, myTeamId: String) {
        perform {
            try playerRepository.setDefaultPlayer(id: id, myTeamId: myTeamId)
            players = try playerRepository.allPlayers()
        }
    }

    func renameMyTeam(id: String, name: String) {
        perform {
            try myTeamRepository.renameMyTeam(id: id, name: name)
            myTeams = try myTeamRepository.myTeams()
        }
    }

    func deleteMyTeam(id: String) {
        perform {
            try myTeamRepository.deleteMyTeam(
                id: id,
                gameRepository: gameRepository,
                playerRepository: playerRepository
            )
            myTeams = try myTeamRepository.myTeams()
            players = try playerRepository.allPlayers()
            games = try gameRepository.games()
            plateAppearances = try gameRepository.plateAppearances()
            pitchingAppearances = try gameRepository.pitchingAppearances()
            inningScores = try gameRepository.allInningScores()
        }
    }

    @discardableResult
    func createGame(
        id: String,
        date: Date,
        myTeamId: String,
        awayTeamName: String,
        location: String?,
        innings: Int?,
        homeScore: Int,
        awayScore: Int,
        isMyTeamHome: Bool
    ) -> Game? {
        perform {
            let game = try gameRepository.createGame(
                id: id,
                date: date,
                myTeamId: myTeamId,
                awayTeamName: awayTeamName,
                location: location,
                innings: innings,
                homeScore: homeScore,
                awayScore: awayScore,
                isMyTeamHome: isMyTeamHome
            )
            games = try gameRepository.games()
            return game
        }
    }

    @discardableResult
    func updateGame(
        gameId: String,
        date: Date,
        myTeamId: String,
        awayTeamName: String,
        location: String?,
        innings: Int?,
        homeScore: Int,
        awayScore: Int,
        isMyTeamHome: Bool
    ) -> Game? {
        perform {
            let game = try gameRepository.updateGame(
                gameId: gameId,
                date: date,
                myTeamId: myTeamId,
                awayTeamName: awayTeamName,
                location: location,
                innings: innings,
                homeScore: homeScore,
                awayScore: awayScore,
                isMyTeamHome: isMyTeamHome
            )
            games = try gameRepository.games()
            return game
        }
    }

    @discardableResult
    func addPlateAppearance(
        gameId: String,
        batterName: String,
        resultType: PlateAppearanceResultType,
        resultDetail: PlateAppearanceResultDetail,
        inning: Int?,
        rbi: Int?
    ) -> PlateAppearance? {
        perform {
            let appearance = try gameRepository.addPlateAppearance(
                gameId: gameId,
                batterName: batterName,
                resultType: resultType,
                resultDetail: resultDetail,
                inning: inning,
                rbi: rbi
            )
            plateAppearances = try gameRepository.plateAppearances()
            return appearance
        }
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
    ) -> PitchingAppearance? {
        perform {
            let appearance = try gameRepository.addPitchingAppearance(
                gameId: gameId,
                pitcherName: pitcherName,
                outsPitched: outsPitched,
                runs: runs,
                earnedRuns: earnedRuns,
                hitsAllowed: hitsAllowed,
                walks: walks,
                strikeouts: strikeouts,
                homeRunsAllowed: homeRunsAllowed
            )
            pitchingAppearances = try gameRepository.pitchingAppearances()
            return appearance
        }
    }

    func updatePlateAppearance(
        id: String,
        batterName: String,
        resultType: PlateAppearanceResultType,
        resultDetail: PlateAppearanceResultDetail,
        inning: Int?,
        rbi: Int?
    ) {
        perform {
            try gameRepository.updatePlateAppearance(
                id: id,
                batterName: batterName,
                resultType: resultType,
                resultDetail: resultDetail,
                inning: inning,
                rbi: rbi
            )
            plateAppearances = try gameRepository.plateAppearances()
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
    ) {
        perform {
            try gameRepository.updatePitchingAppearance(
                id: id,
                pitcherName: pitcherName,
                outsPitched: outsPitched,
                runs: runs,
                earnedRuns: earnedRuns,
                hitsAllowed: hitsAllowed,
                walks: walks,
                strikeouts: strikeouts,
                homeRunsAllowed: homeRunsAllowed
            )
            pitchingAppearances = try gameRepository.pitchingAppearances()
        }
    }

    func deleteGame(id: String) {
        perform {
            try gameRepository.deleteGame(id: id)
            games = try gameRepository.games()
            inningScores = try gameRepository.allInningScores()
            plateAppearances = try gameRepository.plateAppearances()
            pitchingAppearances = try gameRepository.pitchingAppearances()
        }
    }

    func deletePlateAppearance(id: String) {
        perform {
            try gameRepository.deletePlateAppearance(id: id)
            plateAppearances = try gameRepository.plateAppearances()
        }
    }

    func deletePitchingAppearance(id: String) {
        perform {
            try gameRepository.deletePitchingAppearance(id: id)
            pitchingAppearances = try gameRepository.pitchingAppearances()
        }
    }

    @discardableResult
    func createMyTeam(name: String, colorKey: String? = nil, isDefault: Bool = false) -> MyTeam? {
        perform {
            let team = try myTeamRepository.createMyTeam(
                name: name,
                colorKey: colorKey,
                isDefault: isDefault
            )
            myTeams = try myTeamRepository.myTeams()
            return team
        }
    }

    func setDefaultMyTeam(id: String) {
        perform {
            try myTeamRepository.setDefaultMyTeam(id: id)
            myTeams = try myTeamRepository.myTeams()
        }
    }

    /// デフォルトチームのデフォルト選手のハイライト。
    var defaultPlayerHighlight: PlayerHighlight? {
        guard let teamId = defaultMyTeam?.id,
              let name = defaultPlayerName(myTeamId: teamId)
        else { return nil }

        let highlight = PlayerHighlight.make(
            playerName: name,
            games: games.filter { $0.myTeamId == teamId },
            plateAppearances: plateAppearances
        )
        return highlight.hasRecords ? highlight : nil
    }

    var seasonSummary: SeasonSummary {
        SeasonSummary.from(
            games: games,
            plateAppearances: plateAppearances,
            pitchingAppearances: pitchingAppearances
        )
    }

    private func perform(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            recover(from: error)
        }
    }

    private func perform<T>(_ work: () throws -> T) -> T? {
        do {
            return try work()
        } catch {
            recover(from: error)
            return nil
        }
    }

    /// rollback しても、保持しているオブジェクトの値は読み直すまで変更後のまま残る。
    /// 読み直しも失敗したときは、元の失敗を伝えることを優先する。
    private func recover(from error: any Error) {
        errorMessage = error.localizedDescription
        try? fetchAll()
    }
}

private extension Array {
    func first(_ keyPath: KeyPath<Element, Bool>) -> Element? {
        first { $0[keyPath: keyPath] }
    }
}
