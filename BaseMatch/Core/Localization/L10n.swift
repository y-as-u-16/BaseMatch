import Foundation

/// 年は桁区切りを付けたくないため、ロケール依存の数値整形を避けて文字列で渡す。
private func plainNumber(_ value: Int) -> String { String(value) }

/// `@Observable` にしないと SwiftUI が言語の変更に気付けず、`String(localized:)` で
/// 組み立てた文言が前の言語のまま画面に残る。
@Observable
final class L10nLanguage {
    static let shared = L10nLanguage()

    /// nil なら端末設定に従う。
    var overrideLocale: Locale?

    private init() {}
}

private func t(_ key: String.LocalizationValue) -> LocalizedStringResource {
    if let locale = L10nLanguage.shared.overrideLocale {
        return LocalizedStringResource(key, locale: locale)
    }
    return LocalizedStringResource(key)
}
/// UI 文言。原文は日本語で、訳は Localizable.xcstrings が持つ。
enum L10n {
    static var appTitle: LocalizedStringResource { t("app.title") }

    static var navHome: LocalizedStringResource { t("nav.home") }
    static var navRecord: LocalizedStringResource { t("nav.record") }
    static var navStats: LocalizedStringResource { t("nav.stats") }

    // Home
    static var homeHeadline: LocalizedStringResource { t("home.headline") }
    static var homeDescription: LocalizedStringResource { t("home.description") }
    static var seasonSummaryTitle: LocalizedStringResource { t("home.seasonSummary.title") }
    static var seasonRecordMetricLabel: LocalizedStringResource { t("home.metric.record") }
    static var seasonAverageMetricLabel: LocalizedStringResource { t("home.metric.average") }
    static var seasonEraMetricLabel: LocalizedStringResource { t("home.metric.era") }
    static var recordGameButton: LocalizedStringResource { t("home.button.recordGame") }
    static var recentGamesTitle: LocalizedStringResource { t("home.recentGames.title") }

    static func seasonSummarySubtitle(_ year: Int) -> LocalizedStringResource {
        t("home.seasonSummary.subtitle \(plainNumber(year))")
    }
    static func seasonRecordLabel(_ wins: Int, _ losses: Int, _ draws: Int) -> LocalizedStringResource {
        t("home.metric.recordValue \(wins) \(losses) \(draws)")
    }
    static func seasonRunsLabel(_ runs: Int) -> LocalizedStringResource {
        t("home.metric.runsValue \(runs)")
    }

    static var homePlayerSectionTitle: LocalizedStringResource { t("home.player.sectionTitle") }
    static var homePlayerHitsLabel: LocalizedStringResource { t("home.player.metric.hits") }
    static var homePlayerHomeRunsLabel: LocalizedStringResource { t("home.player.metric.hr") }
    static var homePlayerOpsLabel: LocalizedStringResource { t("home.player.metric.ops") }

    static func homePlayerHitStreak(_ games: Int) -> LocalizedStringResource {
        t("home.player.hitStreak \(games)")
    }

    // Record / calendar
    static var recordTitle: LocalizedStringResource { t("record.title") }
    static var addGameButton: LocalizedStringResource { t("record.addGame") }
    static var noGamesOnSelectedDate: LocalizedStringResource { t("record.noGamesOnDate") }
    static var playerSectionTitle: LocalizedStringResource { t("player.sectionTitle") }
    static var addPlayerButton: LocalizedStringResource { t("player.addButton") }
    static var addPlayerTitle: LocalizedStringResource { t("player.addTitle") }
    static var playerNameLabel: LocalizedStringResource { t("player.nameLabel") }
    static var playerNameDuplicated: LocalizedStringResource { t("player.validation.nameDuplicated") }
    static var playerNotFound: LocalizedStringResource { t("player.notFound") }
    static var playerEmptyHint: LocalizedStringResource { t("player.empty") }
    static var deletePlayerTitle: LocalizedStringResource { t("player.deleteTitle") }
    static var deletePlayerMessage: LocalizedStringResource { t("player.deleteMessage") }
    static var directInputLabel: LocalizedStringResource { t("player.directInput") }
    static var statsFilterAllPlayers: LocalizedStringResource { t("stats.filterAllPlayers") }

    static var gameResultWin: LocalizedStringResource { t("game.result.win") }
    static var gameResultDraw: LocalizedStringResource { t("game.result.draw") }
    static var gameResultInProgress: LocalizedStringResource { t("game.result.inProgress") }
    static var gameResultLoss: LocalizedStringResource { t("game.result.loss") }

    static var jumpToTodayButton: LocalizedStringResource { t("record.jumpToToday") }

    // Create / edit game
    static var createGameTitle: LocalizedStringResource { t("game.create.title") }
    static var editGameTitle: LocalizedStringResource { t("game.edit.title") }
    static var gameDateLabel: LocalizedStringResource { t("game.field.date") }
    static var gameInfoSection: LocalizedStringResource { t("game.section.info") }
    static var awayTeamNameLabel: LocalizedStringResource { t("game.field.awayTeamName") }
    static var awayTeamNameRequired: LocalizedStringResource { t("game.validation.awayTeamNameRequired") }
    static var scoreRequired: LocalizedStringResource { t("game.validation.scoreRequired") }
    static var scoreMustBeNonNegative: LocalizedStringResource { t("game.validation.scoreNonNegative") }
    static var inningsCountMustBePositive: LocalizedStringResource { t("game.validation.inningsCountPositive") }
    static var locationOptionalLabel: LocalizedStringResource { t("game.field.locationOptional") }
    static var inningsCountLabel: LocalizedStringResource { t("game.field.inningsCount") }
    static var inningScoresLabel: LocalizedStringResource { t("game.field.inningScores") }
    static var inningScoresHint: LocalizedStringResource { t("game.field.inningScoresHint") }
    static var topHalfLabel: LocalizedStringResource { t("game.field.topHalf") }
    static var bottomHalfLabel: LocalizedStringResource { t("game.field.bottomHalf") }
    static var battingOrderLabel: LocalizedStringResource { t("game.field.battingOrder") }
    static var battingOrderHint: LocalizedStringResource { t("game.field.battingOrderHint") }
    static var myTeamBattingFirstLabel: LocalizedStringResource { t("game.field.myTeamBattingFirst") }
    static var myTeamBattingSecondLabel: LocalizedStringResource { t("game.field.myTeamBattingSecond") }
    static var detailMyTeamBattingFirst: LocalizedStringResource { t("game.detail.myTeamBattingFirst") }
    static var detailMyTeamBattingSecond: LocalizedStringResource { t("game.detail.myTeamBattingSecond") }
    static var myTeamScoreboardLabel: LocalizedStringResource { t("game.scoreboard.myTeam") }
    static var opponentScoreboardLabel: LocalizedStringResource { t("game.scoreboard.opponent") }
    static func inningHalfTeamAccessibilityLabel(
        _ inning: Int,
        _ half: String,
        _ team: String
    ) -> LocalizedStringResource {
        t("game.field.inningRunsTeamAccessibility \(inning) \(half) \(team)")
    }
    static var totalScoreLabel: LocalizedStringResource { t("game.field.totalScore") }
    static func inningNumberLabel(_ inning: Int) -> LocalizedStringResource {
        t("game.field.inningNumber \(inning)")
    }
    static var createButton: LocalizedStringResource { t("common.create") }
    static var saveChangesButton: LocalizedStringResource { t("common.saveChanges") }
    static var gameUpdatedMessage: LocalizedStringResource { t("game.updatedMessage") }

    // Game detail
    static var gameDetailTitle: LocalizedStringResource { t("game.detail.title") }
    static var gameNotFound: LocalizedStringResource { t("game.notFound") }
    static var gameNotSpecified: LocalizedStringResource { t("game.validation.gameRequired") }
    static var addPlateAppearanceButton: LocalizedStringResource { t("game.detail.addPlateAppearance") }
    static var addPitchingButton: LocalizedStringResource { t("game.detail.addPitching") }
    static var emptyPlateAppearances: LocalizedStringResource { t("game.detail.emptyPlateAppearances") }
    static var lineScoreTitle: LocalizedStringResource { t("game.detail.lineScore") }
    static var lineScoreTotalHeader: LocalizedStringResource { t("game.detail.lineScoreTotal") }
    static func lineScoreSpokenInning(_ inning: Int, _ runs: Int) -> LocalizedStringResource {
        t("game.detail.lineScoreSpokenInning \(inning) \(runs)")
    }
    static func lineScoreSpokenRow(_ team: String, _ innings: String, _ total: Int) -> LocalizedStringResource {
        t("game.detail.lineScoreSpokenRow \(team) \(innings) \(total)")
    }
    static var emptyPitchingAppearances: LocalizedStringResource { t("game.detail.emptyPitching") }

    static func plateAppearanceListSubtitle(_ inning: String, _ rbi: Int) -> LocalizedStringResource {
        t("game.detail.paSubtitle \(inning) \(rbi)")
    }
    static func pitchingOutsTitle(_ innings: String) -> LocalizedStringResource {
        t("game.detail.pitchingOuts \(innings)")
    }

    // Plate appearance input
    static var plateAppearanceInputTitle: LocalizedStringResource { t("pa.input.title") }
    static var playerNameRequired: LocalizedStringResource { t("validation.playerNameRequired") }
    static var inningMustBePositive: LocalizedStringResource { t("pa.validation.inningPositive") }
    static var rbiMustBeNonNegative: LocalizedStringResource { t("pa.validation.rbiNonNegative") }
    static var plateAppearanceNotFound: LocalizedStringResource { t("plateAppearance.notFound") }
    static var batterNameLabel: LocalizedStringResource { t("pa.field.batterName") }
    static var inningLabel: LocalizedStringResource { t("pa.field.inning") }
    static var rbiLabel: LocalizedStringResource { t("pa.field.rbi") }
    static var hitSectionTitle: LocalizedStringResource { t("pa.section.hit") }
    static var outSectionTitle: LocalizedStringResource { t("pa.section.out") }
    static var onBaseSectionTitle: LocalizedStringResource { t("pa.section.onBase") }
    static var saveButton: LocalizedStringResource { t("common.save") }
    static var saveAndNextButton: LocalizedStringResource { t("pa.saveAndNext") }

    static func plateAppearanceSaved(_ batter: String, _ result: String) -> LocalizedStringResource {
        t("pa.saved \(batter) \(result)")
    }

    // Pitching input
    static var pitchingInputTitle: LocalizedStringResource { t("pitching.input.title") }
    static var pitcherNameLabel: LocalizedStringResource { t("pitching.field.pitcherName") }
    static var runsLabel: LocalizedStringResource { t("pitching.field.runs") }
    static var earnedRunsLabel: LocalizedStringResource { t("pitching.field.earnedRuns") }
    static var hitsAllowedLabel: LocalizedStringResource { t("pitching.field.hitsAllowed") }
    static var walksAllowedLabel: LocalizedStringResource { t("pitching.field.walksAllowed") }
    static var strikeoutsLabel: LocalizedStringResource { t("pitching.field.strikeouts") }
    static var homeRunsAllowedLabel: LocalizedStringResource { t("pitching.field.homeRunsAllowed") }
    static var pitchingInningsLabel: LocalizedStringResource { t("pitching.field.innings") }
    static var outsPitchedRequired: LocalizedStringResource { t("pitching.validation.outsRequired") }
    static var valueMustBeNonNegative: LocalizedStringResource { t("pitching.validation.valueNonNegative") }
    static var pitchingAppearanceNotFound: LocalizedStringResource { t("pitching.notFound") }

    // Stats
    static var statsTitle: LocalizedStringResource { t("stats.title") }
    static var statsPeriodAll: LocalizedStringResource { t("stats.period.all") }
    static var statsEmptyTitle: LocalizedStringResource { t("stats.empty.title") }
    static var statsEmptyMessage: LocalizedStringResource { t("stats.empty.message") }
    static var statsEmptyCta: LocalizedStringResource { t("stats.empty.cta") }
    static var battingStatsTitle: LocalizedStringResource { t("stats.batting.title") }
    static var pitchingStatsTitle: LocalizedStringResource { t("stats.pitching.title") }
    static var noBattingStatsLabel: LocalizedStringResource { t("stats.batting.none") }
    static var noPitchingStatsLabel: LocalizedStringResource { t("stats.pitching.none") }
    static var reloadButton: LocalizedStringResource { t("common.reload") }

    static func statsPeriodMonth(_ year: Int, _ month: Int) -> LocalizedStringResource {
        t("stats.period.month \(plainNumber(year)) \(month)")
    }
    static func battingStatsSummary(_ hits: Int, _ hr: Int, _ ops: String) -> LocalizedStringResource {
        t("stats.batting.summary \(hits) \(hr) \(ops)")
    }
    static func pitchingStatsSummary(_ strikeouts: Int, _ whip: String, _ games: Int) -> LocalizedStringResource {
        t("stats.pitching.summary \(strikeouts) \(whip) \(games)")
    }

    // My team
    static var addMyTeamButton: LocalizedStringResource { t("myTeam.addButton") }
    static var addMyTeamTitle: LocalizedStringResource { t("myTeam.addTitle") }
    static var myTeamNameLabel: LocalizedStringResource { t("myTeam.field.name") }
    static var myTeamNameRequired: LocalizedStringResource { t("myTeam.validation.nameRequired") }
    static var myTeamNotFound: LocalizedStringResource { t("myTeam.notFound") }
    static var myTeamSelectLabel: LocalizedStringResource { t("myTeam.selectLabel") }
    static var selectMyTeamRequired: LocalizedStringResource { t("myTeam.validation.selectRequired") }
    static var noMyTeamsForGameTitle: LocalizedStringResource { t("myTeam.empty.title") }
    static var noMyTeamsForGameSubtitle: LocalizedStringResource { t("myTeam.empty.subtitle") }
    static var settingsAppearanceSection: LocalizedStringResource { t("settings.appearanceSection") }
    static var settingsLanguage: LocalizedStringResource { t("settings.language") }
    static var settingsTheme: LocalizedStringResource { t("settings.theme") }
    static var followSystemLabel: LocalizedStringResource { t("settings.followSystem") }
    static var lightThemeLabel: LocalizedStringResource { t("settings.themeLight") }
    static var darkThemeLabel: LocalizedStringResource { t("settings.themeDark") }

    static var editPlateAppearanceTitle: LocalizedStringResource { t("plateAppearance.editTitle") }
    static var editPitchingTitle: LocalizedStringResource { t("pitching.editTitle") }
    static var recordNotFound: LocalizedStringResource { t("record.notFound") }

    static var deleteButton: LocalizedStringResource { t("common.delete") }
    static var deleteCannotUndo: LocalizedStringResource { t("common.deleteCannotUndo") }
    static var deleteGameTitle: LocalizedStringResource { t("game.delete.title") }
    static var deleteGameMessage: LocalizedStringResource { t("game.delete.message") }
    static var deletePlateAppearanceTitle: LocalizedStringResource { t("plateAppearance.delete.title") }
    static var deletePitchingTitle: LocalizedStringResource { t("pitching.delete.title") }

    static var renameMyTeamAction: LocalizedStringResource { t("myTeam.renameAction") }
    static var renameMyTeamTitle: LocalizedStringResource { t("myTeam.renameTitle") }
    static var deleteMyTeamTitle: LocalizedStringResource { t("myTeam.deleteTitle") }
    static var deleteMyTeamMessage: LocalizedStringResource { t("myTeam.deleteMessage") }
    static var deleteMyTeamLastHint: LocalizedStringResource { t("myTeam.deleteLastHint") }

    static var renamePlayerAction: LocalizedStringResource { t("player.renameAction") }
    static var renamePlayerTitle: LocalizedStringResource { t("player.renameTitle") }
    static var setDefaultPlayerAction: LocalizedStringResource { t("player.setDefaultAction") }
    static var setDefaultPlayerHint: LocalizedStringResource { t("player.setDefaultHint") }
    static var defaultPlayerBadge: LocalizedStringResource { t("player.defaultBadge") }

    static var defaultMyTeamBadge: LocalizedStringResource { t("myTeam.defaultBadge") }
    static func defaultMyTeamName(_ name: String) -> LocalizedStringResource { t("myTeam.defaultName \(name)") }
    static var setDefaultMyTeamHint: LocalizedStringResource { t("myTeam.setDefaultHint") }
    static var setDefaultMyTeamAccessibility: LocalizedStringResource { t("myTeam.setDefaultAccessibility") }
    static var myTeamCreatedMessage: LocalizedStringResource { t("myTeam.createdMessage") }
    static var unknownMyTeamLabel: LocalizedStringResource { t("myTeam.unknown") }
    static var defaultPlayerName: LocalizedStringResource { t("common.defaultPlayerName") }

    static var cancelButton: LocalizedStringResource { t("common.cancel") }
    static var saveFailed: LocalizedStringResource { t("common.saveFailed") }
    static var deleteFailed: LocalizedStringResource { t("common.deleteFailed") }
    static var loadFailed: LocalizedStringResource { t("common.loadFailed") }
    static var addButton: LocalizedStringResource { t("common.add") }
    static var doneButton: LocalizedStringResource { t("common.done") }
    static var closeButton: LocalizedStringResource { t("common.close") }
    static var retryButton: LocalizedStringResource { t("common.retry") }
    static var opensInBrowserHint: LocalizedStringResource { t("common.opensInBrowser") }

    // Settings
    static var settingsTitle: LocalizedStringResource { t("settings.title") }
    static var settingsMyTeamSection: LocalizedStringResource { t("settings.myTeamSection") }
    static var settingsMyTeamEmpty: LocalizedStringResource { t("settings.myTeamEmpty") }
    static var settingsTooltipOpen: LocalizedStringResource { t("settings.tooltipOpen") }
    static var settingsAboutSection: LocalizedStringResource { t("settings.aboutSection") }
    static var settingsPrivacyPolicy: LocalizedStringResource { t("settings.privacyPolicy") }
    /// 翻訳と同じ仕組みで選び、画面の文言とリンク先の言語がずれないようにする。
    static var privacyPolicyURL: URL { URL(string: String(localized: t("settings.privacyPolicyURL")))! }
    static var settingsAdPrivacy: LocalizedStringResource { t("settings.adPrivacy") }
    static var settingsAdPrivacyError: LocalizedStringResource { t("settings.adPrivacyError") }
    static var settingsVersion: LocalizedStringResource { t("settings.version") }

    // Ad-free subscription
    static var settingsAdsSection: LocalizedStringResource { t("settings.adsSection") }
    static var adFreeRemoveAds: LocalizedStringResource { t("adFree.removeAds") }
    static var adFreeSubscribed: LocalizedStringResource { t("adFree.subscribed") }
    static var adFreeManageHint: LocalizedStringResource { t("adFree.manageHint") }
    static var adFreeRestore: LocalizedStringResource { t("adFree.restore") }
    static var adFreeHeadline: LocalizedStringResource { t("adFree.headline") }
    static var adFreeDescription: LocalizedStringResource { t("adFree.description") }
    static var adFreeCancelAnytime: LocalizedStringResource { t("adFree.cancelAnytime") }
    static var adFreeUnavailable: LocalizedStringResource { t("adFree.unavailable") }
    static var adFreeTermsOfUse: LocalizedStringResource { t("adFree.termsOfUse") }
    static var adFreePendingTitle: LocalizedStringResource { t("adFree.pending.title") }
    static var adFreePendingMessage: LocalizedStringResource { t("adFree.pending.message") }
    static var adFreeNotAllowedTitle: LocalizedStringResource { t("adFree.notAllowed.title") }
    static var adFreeNotAllowedMessage: LocalizedStringResource { t("adFree.notAllowed.message") }
    static var adFreeFailedTitle: LocalizedStringResource { t("adFree.failed.title") }
    static var adFreeFailedMessage: LocalizedStringResource { t("adFree.failed.message") }
    static var adFreeRestoredTitle: LocalizedStringResource { t("adFree.restored.title") }
    static var adFreeRestoredMessage: LocalizedStringResource { t("adFree.restored.message") }
    static var adFreeNothingToRestoreTitle: LocalizedStringResource { t("adFree.nothingToRestore.title") }
    static var adFreeNothingToRestoreMessage: LocalizedStringResource { t("adFree.nothingToRestore.message") }
    static var adFreeRestoreFailedTitle: LocalizedStringResource { t("adFree.restoreFailed.title") }
    static var adFreeRestoreFailedMessage: LocalizedStringResource { t("adFree.restoreFailed.message") }
    static func adFreePrice(_ displayPrice: String) -> LocalizedStringResource { t("adFree.price \(displayPrice)") }
    static func adFreeSubscribe(_ displayPrice: String) -> LocalizedStringResource {
        t("adFree.subscribe \(displayPrice)")
    }
    static func adFreeTerms(_ productName: String) -> LocalizedStringResource { t("adFree.terms \(productName)") }

    // Stats mini metric labels
    static var statsHitsLabel: LocalizedStringResource { t("stats.metric.hits") }
    static var statsHomeRunsLabel: LocalizedStringResource { t("stats.metric.homeRuns") }
    static var statsOpsLabel: LocalizedStringResource { t("stats.metric.ops") }
    static var statsStrikeoutsLabel: LocalizedStringResource { t("stats.metric.strikeouts") }
    static var statsWhipLabel: LocalizedStringResource { t("stats.metric.whip") }
    static var statsAppearancesLabel: LocalizedStringResource { t("stats.metric.appearances") }
    static var statsPeriodSectionLabel: LocalizedStringResource { t("stats.periodSection") }

    // Scores
    static func batterLine(hits: Int, atBats: Int, rbi: Int) -> LocalizedStringResource {
        rbi > 0
            ? t("game.detail.batterLineRbi \(hits) \(atBats) \(rbi)")
            : t("game.detail.batterLine \(hits) \(atBats)")
    }
    static func pitcherLine(hits: Int, runs: Int, earnedRuns: Int, walks: Int, strikeouts: Int) -> LocalizedStringResource {
        t("game.detail.pitcherLine \(hits) \(runs) \(earnedRuns) \(walks) \(strikeouts)")
    }
    static func inningsPitched(_ innings: String) -> LocalizedStringResource {
        t("game.detail.inningsPitched \(innings)")
    }
    static var gameActionsLabel: LocalizedStringResource { t("game.detail.actions") }
    static var gameResultShortWin: LocalizedStringResource { t("game.result.short.win") }
    static var gameResultShortDraw: LocalizedStringResource { t("game.result.short.draw") }
    static var gameResultShortLoss: LocalizedStringResource { t("game.result.short.loss") }
    static var gameResultShortInProgress: LocalizedStringResource { t("game.result.short.inProgress") }
    static var statsRbiLabel: LocalizedStringResource { t("stats.metric.rbi") }
    static var statsInningsLabel: LocalizedStringResource { t("stats.metric.innings") }
    static var statsFilterLabel: LocalizedStringResource { t("stats.filter") }
    static var statsCategoryLabel: LocalizedStringResource { t("stats.category") }
    static var extraOutsLabel: LocalizedStringResource { t("pitching.field.extraOuts") }

    static func inningsShort(_ innings: Int) -> LocalizedStringResource { t("innings.short \(innings)") }

    /// 日本語は「3回」「1回1/3」、英語は "3.0"/"1.1" と書式そのものが変わるため
    /// 完成形の文字列ではなくキーを言語側で切り替える。
    static func inningsFromOuts(_ outs: Int) -> LocalizedStringResource {
        let innings = outs / 3
        let rest = outs % 3
        return rest == 0 ? t("innings.whole \(innings)") : t("innings.fraction \(innings) \(rest)")
    }
}

extension PlateAppearanceResultType {
    var localizedLabel: LocalizedStringResource {
        switch self {
        case .hit: t("result.type.hit")
        case .out: t("result.type.out")
        case .walk: t("result.type.walk")
        case .error: t("result.type.error")
        }
    }
}

extension PlateAppearanceResultDetail {
    var localizedLabel: LocalizedStringResource {
        switch self {
        case .single: t("result.detail.single")
        case .double: t("result.detail.double")
        case .triple: t("result.detail.triple")
        case .hr: t("result.detail.hr")
        case .k: t("result.detail.k")
        case .ground: t("result.detail.ground")
        case .fly: t("result.detail.fly")
        case .line: t("result.detail.line")
        case .dp: t("result.detail.dp")
        case .sacBunt: t("result.detail.sacBunt")
        case .sacFly: t("result.detail.sacFly")
        case .other: t("result.detail.other")
        case .bb: t("result.detail.bb")
        case .hbp: t("result.detail.hbp")
        case .e: t("result.detail.e")
        }
    }

    /// 英語はスコアブックの略号、日本語は名称そのもの。
    var shortLabel: LocalizedStringResource {
        switch self {
        case .single: t("result.short.single")
        case .double: t("result.short.double")
        case .triple: t("result.short.triple")
        case .hr: t("result.short.hr")
        case .k: t("result.short.k")
        case .ground: t("result.short.ground")
        case .fly: t("result.short.fly")
        case .line: t("result.short.line")
        case .dp: t("result.short.dp")
        case .sacBunt: t("result.short.sacBunt")
        case .sacFly: t("result.short.sacFly")
        case .other: t("result.short.other")
        case .bb: t("result.short.bb")
        case .hbp: t("result.short.hbp")
        case .e: t("result.short.e")
        }
    }
}

extension Date {
    /// 一覧に出す短い日付。今年以外は取り違えるので年を付ける。
    func gameDayLabel(locale: Locale, now: Date = Date()) -> String {
        let isThisYear = Calendar.current.isDate(self, equalTo: now, toGranularity: .year)
        let format = Date.FormatStyle(locale: locale).month(.abbreviated).day()
        return formatted(isThisYear ? format : format.year())
    }

    var dateKey: Date {
        Calendar.current.startOfDay(for: self)
    }
}
