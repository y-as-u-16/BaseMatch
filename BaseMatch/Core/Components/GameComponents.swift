import SwiftUI

enum GameRecordResult {
    case win, draw, loss, inProgress

    var label: LocalizedStringResource {
        switch self {
        case .win: L10n.gameResultWin
        case .draw: L10n.gameResultDraw
        case .loss: L10n.gameResultLoss
        case .inProgress: L10n.gameResultInProgress
        }
    }

    /// 一覧とカレンダーに出す1文字。
    var shortLabel: LocalizedStringResource {
        switch self {
        case .win: L10n.gameResultShortWin
        case .draw: L10n.gameResultShortDraw
        case .loss: L10n.gameResultShortLoss
        case .inProgress: L10n.gameResultShortInProgress
        }
    }

    static func from(game: Game) -> Self {
        if game.isScoreless { return .inProgress }
        let mine = game.myTeamScore ?? 0
        let opponent = game.opponentScore ?? 0
        if mine == opponent { return .draw }
        return mine > opponent ? .win : .loss
    }
}

/// 日付・勝敗と、両チームの得点を大きく並べた面。自チームは常に左。
struct MatchupView: View {
    @Environment(\.locale) private var locale

    let game: Game
    let myTeamName: String
    var scoreSize: CGFloat = 116

    private var result: GameRecordResult { .from(game: game) }

    private var caption: String {
        [game.date.gameDayLabel(locale: locale), game.location?.normalizedOptional]
            .compactMap(\.self)
            .joined(separator: "  ")
    }

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            HStack(alignment: .firstTextBaseline) {
                Text(caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: Spacing.xs)
                Text(result.label)
                    .fontWeight(.bold)
                    .foregroundStyle(result == .win ? Color.accentColor : .secondary)
                    .layoutPriority(1)
            }
            .font(.subheadline)

            HStack(alignment: .top, spacing: Spacing.sm) {
                side(name: myTeamName, score: game.myTeamScore ?? 0, isDimmed: result == .loss)
                side(name: game.awayTeamName, score: game.opponentScore ?? 0, isDimmed: result == .win)
            }
        }
    }

    private func side(name: String, score: Int, isDimmed: Bool) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: "\(score)")
                .scoreFont(scoreSize, relativeTo: .largeTitle)
            Text(name)
                .font(.headline)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(isDimmed ? .secondary : .primary)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(name) \(score)"))
    }
}

/// 回ごとの得点表。先攻が上段。
/// 横スクロールにすると隠れた列に気づかれないため、回数に関わらず一画面に収める。
struct LineScoreView: View {
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let topName: String
    let topRuns: [Int]
    let bottomName: String
    let bottomRuns: [Int]

    private static let totalWidth: CGFloat = 34

    private var inningCount: Int { max(topRuns.count, bottomRuns.count) }

    /// 回が増えても名前の欄を残すため、列を順に細くする。
    private var inningWidth: CGFloat {
        switch inningCount {
        case ...7: 25
        case ...9: 21
        default: 190 / CGFloat(inningCount)
        }
    }

    /// 大きい文字では名前と数字が1行に入らないため、名前を上の行に出す。
    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        VStack(spacing: Spacing.xs) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ForEach(1...max(inningCount, 1), id: \.self) { inning in
                    cell { Text(verbatim: "\(inning)") }
                }
                Text(L10n.lineScoreTotalHeader)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(width: Self.totalWidth, alignment: .trailing)
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            teamRow(name: topName, runs: topRuns)
            teamRow(name: bottomName, runs: bottomRuns)
        }
        // 表のままだと数字が1セルずつ文脈なしに読まれるため、チームごとの1文にまとめる。
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.lineScoreTitle)
        .accessibilityValue(
            [spokenRow(name: topName, runs: topRuns), spokenRow(name: bottomName, runs: bottomRuns)]
                .joined(separator: "\n")
        )
    }

    @ViewBuilder
    private func teamRow(name: String, runs: [Int]) -> some View {
        if isStacked {
            VStack(alignment: .leading, spacing: 0) {
                teamName(name)
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    numbers(runs)
                }
            }
        } else {
            HStack(spacing: 0) {
                teamName(name)
                    .frame(maxWidth: .infinity, alignment: .leading)
                numbers(runs)
            }
        }
    }

    private func teamName(_ name: String) -> some View {
        Text(name)
            .font(.subheadline.weight(.medium))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    @ViewBuilder
    private func numbers(_ runs: [Int]) -> some View {
        ForEach(0..<inningCount, id: \.self) { index in
            // 表裏で回数が違っても列がずれないよう、短い側を "-" で埋める。
            let value = index < runs.count ? runs[index] : nil
            cell {
                Text(verbatim: value.map { "\($0)" } ?? "-")
                    .scoreFont(19, weight: .semibold, relativeTo: .subheadline)
            }
            .foregroundStyle((value ?? 0) == 0 ? .secondary : .primary)
        }
        Text(verbatim: "\(runs.reduce(0, +))")
            .scoreFont(22, relativeTo: .subheadline)
            .frame(width: Self.totalWidth, alignment: .trailing)
    }

    private func cell(@ViewBuilder content: () -> some View) -> some View {
        content()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: inningWidth)
    }

    private func spokenRow(name: String, runs: [Int]) -> String {
        let innings = runs.enumerated().map { index, value in
            String(localized: L10n.lineScoreSpokenInning(index + 1, value))
        }
        let joined = innings.formatted(.list(type: .and).locale(locale))
        return String(localized: L10n.lineScoreSpokenRow(name, joined, runs.reduce(0, +)))
    }
}

extension LineScoreView {
    /// 回ごとの得点が無い試合では nil。
    init?(game: Game, myTeamName: String, store: AppStore) {
        let top = store.inningRuns(gameId: game.id, isHome: false)
        let bottom = store.inningRuns(gameId: game.id, isHome: true)
        guard !top.isEmpty || !bottom.isEmpty else { return nil }
        self.init(
            topName: game.isMyTeamHome ? game.awayTeamName : myTeamName,
            topRuns: top,
            bottomName: game.isMyTeamHome ? myTeamName : game.awayTeamName,
            bottomRuns: bottom
        )
    }
}

/// ホームと記録タブで共有する試合の行。得点は「自チーム-相手」の順。
struct GameRow: View {
    enum Detail {
        case date
        /// 日付が見出しに出ている一覧用。
        case location
    }

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title2) private var resultWidth: CGFloat = 24

    let game: Game
    let teamName: String?
    var detail: Detail = .date

    private var result: GameRecordResult { .from(game: game) }

    private var caption: String {
        let detailText = switch detail {
        case .date: game.date.gameDayLabel(locale: locale)
        case .location: game.location?.normalizedOptional
        }
        return [teamName, detailText].compactMap(\.self).joined(separator: " · ")
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                names
                HStack(spacing: Spacing.sm) {
                    resultMark
                    score
                }
            }
        } else {
            HStack(spacing: Spacing.sm) {
                resultMark.frame(width: resultWidth)
                names
                Spacer(minLength: Spacing.xs)
                score.layoutPriority(1)
            }
        }
    }

    private var resultMark: some View {
        Text(result.shortLabel)
            .scoreFont(22)
            .foregroundStyle(result == .win ? Color.accentColor : .secondary)
            .accessibilityLabel(result.label)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: Spacing.hairline) {
            Text(game.awayTeamName)
                .font(.body.weight(.semibold))
            if !caption.isEmpty {
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(2)
    }

    private var score: some View {
        Text(verbatim: "\(game.myTeamScore ?? 0)-\(game.opponentScore ?? 0)")
            .scoreFont(28)
    }
}

/// ナビゲーションバーの「＋」。
struct AddGameButton: View {
    let action: () -> Void

    var body: some View {
        if #available(iOS 26, *) {
            button.buttonStyle(.glassProminent)
        } else {
            button
        }
    }

    private var button: some View {
        Button(action: action) {
            Image(systemName: "plus")
        }
        .accessibilityLabel(L10n.addGameButton)
    }
}
