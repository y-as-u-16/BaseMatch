import SwiftUI

/// go_router のパス定義に相当する画面遷移。
enum GameRoute: Hashable {
    case create(date: Date)
    case edit(gameId: String)
    case detail(gameId: String)
    case plateAppearanceInput(gameId: String)
    case pitchingInput(gameId: String)
    case plateAppearanceEdit(recordId: String)
    case pitchingEdit(recordId: String)

    @ViewBuilder
    func destination() -> some View {
        switch self {
        case let .create(date):
            CreateGameView(initialDate: date)
        case let .edit(gameId):
            CreateGameView(editGameId: gameId)
        case let .detail(gameId):
            GameDetailView(gameId: gameId)
        case let .plateAppearanceInput(gameId):
            PlateAppearanceInputView(gameId: gameId)
        case let .pitchingInput(gameId):
            PitchingInputView(gameId: gameId)
        case let .plateAppearanceEdit(recordId):
            PlateAppearanceInputView(editRecordId: recordId)
        case let .pitchingEdit(recordId):
            PitchingInputView(editRecordId: recordId)
        }
    }
}

/// 勝敗表示。移行元の GameRecordResult。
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

    static func from(myTeamScore: Int, opponentScore: Int) -> Self {
        if myTeamScore == opponentScore { return .draw }
        return myTeamScore > opponentScore ? .win : .loss
    }

    static func from(game: Game) -> Self {
        if game.isScoreless { return .inProgress }
        return .from(myTeamScore: game.myTeamScore ?? 0, opponentScore: game.opponentScore ?? 0)
    }

    func color(_ colors: AppColors) -> Color {
        switch self {
        case .win: colors.winColor
        case .draw: colors.drawColor
        case .loss: colors.lossColor
        case .inProgress: colors.onSurfaceVariant
        }
    }
}

/// ホームと記録タブで共有する試合カード。
struct GameRecordCard: View {
    @Environment(\.appColors) private var colors

    let game: Game
    let title: String

    private var myTeamScore: Int { game.myTeamScore ?? 0 }
    private var opponentScore: Int { game.opponentScore ?? 0 }
    private var result: GameRecordResult { .from(game: game) }

    private var badgeTint: Color { result.color(colors) }

    /// 負けは中立色のため、強く出すと画面が濁る。効いている結果だけ濃く出す。
    private var accentStrength: Double {
        result == .loss || result == .inProgress ? 0.45 : 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Text(game.date.slashDateLabel)
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(colors.onSurfaceVariant)

                Spacer(minLength: 0)

                StatusBadge(title: result.label, tint: badgeTint)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(colors.onSurfaceVariant)
                    .accessibilityHidden(true)
            }

            Text(title)
                .font(.headline)
                .foregroundStyle(colors.onSurface)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            // タイトルが「自チーム vs 相手」の順のため、スコアも同じ並びにする。
            ScoreBoardView(
                homeName: String(localized: L10n.myTeamScoreboardLabel),
                homeScore: myTeamScore,
                awayName: String(localized: L10n.opponentScoreboardLabel),
                awayScore: opponentScore,
                compact: true
            )

            if let location = game.location?.normalizedOptional {
                Label(location, systemImage: "mappin.and.ellipse")
                    .font(.caption)
                    .foregroundStyle(colors.onSurfaceVariant)
                    .lineLimit(1)
            }
        }
        .cardStyle()
        // 勝敗はバッジの文字でも示すため、この帯は色だけに依存しない補助。
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(badgeTint)
                .frame(width: Spacing.xxs)
                .opacity(accentStrength)
        }
        .clipShape(.rect(cornerRadius: Radius.medium, style: .continuous))
        .contentShape(.rect(cornerRadius: Radius.medium, style: .continuous))
    }
}

private struct OpenCreatedGameKey: EnvironmentKey {
    static let defaultValue: ((String) -> Void)? = nil
}

extension EnvironmentValues {
    /// 作成画面から、作った試合の詳細へ進む。NavigationPath を持つ画面が差し込む。
    var openCreatedGame: ((String) -> Void)? {
        get { self[OpenCreatedGameKey.self] }
        set { self[OpenCreatedGameKey.self] = newValue }
    }
}

extension View {
    /// 作成直後は打席を入れたい場面が多いため、作成画面を試合詳細に差し替える。
    /// 戻るで作成画面に戻すと、もう一度作成して二重登録を招く。
    func opensCreatedGame(in path: Binding<NavigationPath>) -> some View {
        environment(\.openCreatedGame) { gameId in
            path.wrappedValue.removeLast()
            path.wrappedValue.append(GameRoute.detail(gameId: gameId))
        }
    }
}
