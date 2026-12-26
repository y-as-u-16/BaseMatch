import SwiftUI

struct GameDetailView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let gameId: String

    @State private var isDeleteGamePresented = false
    @State private var plateAppearanceToDelete: PlateAppearance?
    @State private var pitchingToDelete: PitchingAppearance?
    @State private var alertMessage: LocalizedStringResource?

    init(gameId: String) {
        self.gameId = gameId
    }

    var body: some View {
        Group {
            if let game = store.game(id: gameId) {
                content(for: game)
            } else {
                ContentUnavailableView(L10n.gameNotFound, systemImage: "questionmark.folder")
            }
        }
        .navigationTitle(L10n.gameDetailTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .confirmationDialog(
            L10n.deleteGameTitle,
            isPresented: $isDeleteGamePresented,
            titleVisibility: .visible
        ) {
            Button(L10n.deleteButton, role: .destructive) {
                alertMessage = failureMessage { try store.deleteGame(id: gameId) }
                if alertMessage == nil { dismiss() }
            }
            Button(L10n.cancelButton, role: .cancel) {}
        } message: {
            Text(L10n.deleteGameMessage)
        }
        .confirmationDialog(
            L10n.deletePlateAppearanceTitle,
            isPresented: .isPresent($plateAppearanceToDelete),
            titleVisibility: .visible
        ) {
            Button(L10n.deleteButton, role: .destructive) {
                if let target = plateAppearanceToDelete {
                    alertMessage = failureMessage { try store.deletePlateAppearance(id: target.id) }
                }
                plateAppearanceToDelete = nil
            }
            Button(L10n.cancelButton, role: .cancel) { plateAppearanceToDelete = nil }
        } message: {
            Text(L10n.deleteCannotUndo)
        }
        .confirmationDialog(
            L10n.deletePitchingTitle,
            isPresented: .isPresent($pitchingToDelete),
            titleVisibility: .visible
        ) {
            Button(L10n.deleteButton, role: .destructive) {
                if let target = pitchingToDelete {
                    alertMessage = failureMessage { try store.deletePitchingAppearance(id: target.id) }
                }
                pitchingToDelete = nil
            }
            Button(L10n.cancelButton, role: .cancel) { pitchingToDelete = nil }
        } message: {
            Text(L10n.deleteCannotUndo)
        }
        .messageAlert($alertMessage)
    }

    private func content(for game: Game) -> some View {
        List {
            scoreSection(for: game)
            battingSection
            pitchingSection
        }
        .listSectionSpacing(Spacing.md)
        .toolbar { toolbarContent }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                NavigationLink(value: GameRoute.edit(gameId: gameId)) {
                    Label(L10n.editGameTitle, systemImage: "pencil")
                }
                Button(L10n.deleteButton, systemImage: "trash", role: .destructive) {
                    isDeleteGamePresented = true
                }
                .tint(.red)
                .accessibilityIdentifier("deleteGame")
            } label: {
                Image(systemName: "ellipsis")
            }
            .accessibilityLabel(L10n.gameActionsLabel)
            .accessibilityIdentifier("gameActions")
        }

        ToolbarItem(placement: .bottomBar) {
            NavigationLink(value: GameRoute.pitchingInput(gameId: gameId)) {
                Text(L10n.addPitchingButton)
            }
            .accessibilityIdentifier("addPitching")
        }
        bottomBarSpacer
        ToolbarItem(placement: .bottomBar) {
            NavigationLink(value: GameRoute.plateAppearanceInput(gameId: gameId)) {
                Text(L10n.addPlateAppearanceButton).fontWeight(.semibold)
            }
            .primaryActionStyle()
            .accessibilityIdentifier("addPlateAppearance")
        }
    }

    private func scoreSection(for game: Game) -> some View {
        let myTeamName = store.teamName(for: game)

        return Section {
            MatchupView(game: game, myTeamName: myTeamName, scoreSize: 84)

            if let lineScore = LineScoreView(game: game, myTeamName: myTeamName, store: store) {
                lineScore.padding(.vertical, Spacing.xxs)
            } else {
                // 得点表があれば上下の並びで分かるため、無いときだけ文字で伝える。
                Text(game.isMyTeamHome ? L10n.detailMyTeamBattingSecond : L10n.detailMyTeamBattingFirst)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var battingSection: some View {
        let lines = BatterLine.from(store.plateAppearances(gameId: gameId))

        return Section {
            if lines.isEmpty {
                Text(L10n.emptyPlateAppearances)
                    .foregroundStyle(.secondary)
            }
            ForEach(lines) { line in
                DisclosureGroup {
                    ForEach(line.appearances, content: plateAppearanceLink)
                } label: {
                    BatterLineRow(line: line)
                        .accessibilityIdentifier("batterLine")
                }
            }
        } header: {
            Text(L10n.battingStatsTitle)
        }
    }

    private func plateAppearanceLink(_ appearance: PlateAppearance) -> some View {
        NavigationLink(value: GameRoute.plateAppearanceEdit(recordId: appearance.id)) {
            LabeledContent {
                Text(L10n.plateAppearanceListSubtitle(
                    appearance.inning?.description ?? "-", appearance.rbi ?? 0
                ))
                .font(.subheadline)
            } label: {
                Text(appearance.resultDetail.localizedLabel)
            }
        }
        .accessibilityIdentifier("plateAppearance")
        .swipeActions { deleteButton { plateAppearanceToDelete = appearance } }
        .contextMenu { deleteButton { plateAppearanceToDelete = appearance } }
    }

    private var pitchingSection: some View {
        let appearances = store.pitchingAppearances(gameId: gameId)

        return Section {
            if appearances.isEmpty {
                Text(L10n.emptyPitchingAppearances)
                    .foregroundStyle(.secondary)
            }
            ForEach(appearances) { appearance in
                NavigationLink(value: GameRoute.pitchingEdit(recordId: appearance.id)) {
                    PitcherLineRow(appearance: appearance)
                }
                .swipeActions { deleteButton { pitchingToDelete = appearance } }
                .contextMenu { deleteButton { pitchingToDelete = appearance } }
            }
        } header: {
            Text(L10n.pitchingStatsTitle)
        }
    }

    /// 確認の前に行が消えて見えるのを避けるため、role は付けず色だけ合わせる。
    private func deleteButton(action: @escaping () -> Void) -> some View {
        Button(L10n.deleteButton, systemImage: "trash", action: action)
            .tint(.red)
    }
}

/// 打者ひとりの行。右に各打席の結果を並べ、安打だけ緑で太くする。
private struct BatterLineRow: View {
    @ScaledMetric(relativeTo: .body) private var resultSize: CGFloat = 17

    let line: BatterLine

    var body: some View {
        // 打席が多いときや大きい文字では、結果を名前の下に回す。
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                summary
                Spacer(minLength: 0)
                results
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                summary
                results
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Spacing.hairline) {
            Text(line.playerName)
                .font(.body.weight(.semibold))
            Text(L10n.batterLine(hits: line.stats.hits, atBats: line.stats.ab, rbi: line.stats.rbi))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .lineLimit(2)
    }

    /// 打席が多くても切れずに折り返せるよう、1つの文章として組む。
    private var results: some View {
        Text(line.appearances.reduce(into: AttributedString()) { text, appearance in
            if !text.characters.isEmpty { text += AttributedString("  ") }
            text += resultText(appearance)
        })
            .accessibilityLabel(
                line.appearances
                    .map { String(localized: $0.resultDetail.localizedLabel) }
                    .joined(separator: ", ")
            )
    }

    private func resultText(_ appearance: PlateAppearance) -> AttributedString {
        let isHit = appearance.resultType == .hit
        // 「フラ／イ」のように語の途中で折り返さないよう、文字の間をつなぐ。
        let label = String(localized: appearance.resultDetail.shortLabel)
            .map(String.init).joined(separator: "\u{2060}")
        var text = AttributedString(label)
        text.swiftUI.font = .system(size: resultSize, weight: isHit ? .heavy : .semibold).width(.condensed)
        text.swiftUI.foregroundColor = isHit ? .accentColor : .secondary
        return text
    }
}

private struct PitcherLineRow: View {
    let appearance: PitchingAppearance

    var body: some View {
        HStack(spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.hairline) {
                Text(appearance.pitcherName)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                Text(L10n.pitcherLine(
                    hits: appearance.hitsAllowed,
                    runs: appearance.runs,
                    earnedRuns: appearance.earnedRuns,
                    walks: appearance.walks,
                    strikeouts: appearance.strikeouts
                ))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(L10n.inningsPitched(String(localized: L10n.inningsFromOuts(appearance.outsPitched))))
                .scoreFont(20)
                .layoutPriority(1)
        }
    }
}
