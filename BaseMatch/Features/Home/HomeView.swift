import SwiftUI

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @Environment(AdsGate.self) private var adsGate
    @Environment(AdFreeStore.self) private var adFreeStore
    @Environment(\.scenePhase) private var scenePhase

    @Binding var selection: AppTab
    @State private var path = NavigationPath()
    @State private var isSettingsPresented = false
    @State private var bannerAd = BannerAdLoader()

    private static let recentGameCount = 4

    /// チームが複数あるときは全チームの試合が混ざるため、特定のチーム名を見出しにしない。
    private var title: String {
        guard store.myTeams.count == 1, let team = store.myTeams.first else {
            return String(localized: L10n.appTitle)
        }
        return team.name
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let latest = store.sortedGames.first {
                    gameList(latest: latest)
                } else {
                    EmptyStateView(
                        systemImage: "baseball",
                        title: L10n.homeHeadline,
                        subtitle: L10n.homeDescription,
                        actionLabel: L10n.recordGameButton,
                        action: createGame
                    )
                }
            }
            .navigationTitle(title)
            .toolbar { toolbarContent }
            .navigationDestination(for: GameRoute.self) { $0.destination() }
            .sheet(isPresented: $isSettingsPresented) {
                NavigationStack { SettingsView() }
            }
        }
        .opensCreatedGame(in: $path)
        .task(id: adsTrigger) { await prepareAds() }
    }

    /// 入力画面や設定を重ねていない、ホームの一覧そのものを見ているとき。
    private var isAtHome: Bool {
        selection == .home && path.isEmpty && !isSettingsPresented
    }

    private var adsTrigger: AdsPreparationTrigger {
        AdsPreparationTrigger(
            isActive: scenePhase == .active,
            hasRecordedGame: !store.games.isEmpty,
            isAtHome: isAtHome,
            allowsAds: adFreeStore.allowsAds
        )
    }

    private func prepareAds() async {
        guard adsTrigger.isReady else { return }
        if await adsGate.mayPrompt() {
            // 起動画面や、前の画面が閉じるアニメーションに確認を重ねない。
            try? await Task.sleep(for: .seconds(1))
        }
        guard !Task.isCancelled else { return }
        // 確認の画面が出ると scenePhase が変わって task は取り消されるため、最後まで走る別の Task に渡す。
        Task { await adsGate.prepare(canInterrupt: { isAtHome }) }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                isSettingsPresented = true
            } label: {
                Image(systemName: "gearshape")
            }
            .accessibilityLabel(L10n.settingsTooltipOpen)
        }
        if #available(iOS 26, *) {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
        }
        ToolbarItem(placement: .topBarTrailing) {
            AddGameButton(action: createGame)
        }
    }

    private func createGame() {
        path.append(GameRoute.create(date: Date()))
    }

    private func gameList(latest: Game) -> some View {
        let summary = store.seasonSummary
        let recentGames = store.sortedGames.dropFirst().prefix(Self.recentGameCount)

        return List {
            Section {
                // NavigationLink にすると行の右に矢印が付き、得点の左右がずれる。
                Button {
                    path.append(GameRoute.detail(gameId: latest.id))
                } label: {
                    MatchupView(game: latest, myTeamName: store.teamName(for: latest))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("latestGame")

                if let lineScore = LineScoreView(
                    game: latest, myTeamName: store.teamName(for: latest), store: store
                ) {
                    lineScore.padding(.vertical, Spacing.xxs)
                }
            }

            Section {
                MetricRow {
                    MetricView(
                        value: String(localized: L10n.seasonRecordLabel(
                            summary.wins, summary.losses, summary.draws
                        )),
                        label: L10n.seasonRecordMetricLabel
                    )
                    MetricView(value: summary.battingAverage, label: L10n.seasonAverageMetricLabel)
                    MetricView(value: summary.era, label: L10n.seasonEraMetricLabel)
                }
                .accessibilityIdentifier("heroScoreboard")
            } header: {
                Text(L10n.seasonSummarySubtitle(summary.year))
            }

            if let highlight = store.defaultPlayerHighlight {
                PlayerHighlightSection(highlight: highlight)
            }

            if !recentGames.isEmpty {
                Section {
                    ForEach(recentGames) { game in
                        NavigationLink(value: GameRoute.detail(gameId: game.id)) {
                            GameRow(game: game, teamName: store.rowTeamName(for: game))
                        }
                        .accessibilityIdentifier("recentGameCard")
                    }
                } header: {
                    Text(L10n.recentGamesTitle)
                }
            }

            BannerAdSection(loader: bannerAd)
        }
        .listSectionSpacing(Spacing.sm)
        .loadsBannerAd(bannerAd)
    }
}

/// デフォルト選手の今季成績。
private struct PlayerHighlightSection: View {
    let highlight: PlayerHighlight

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack {
                    Text(highlight.playerName)
                        .font(.body.weight(.semibold))
                    Spacer(minLength: Spacing.xs)
                    // 1試合では「連続」と言えないため、2試合以上のときだけ出す。
                    if highlight.hitStreak >= 2 {
                        Text(L10n.homePlayerHitStreak(highlight.hitStreak))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }
                }

                MetricRow {
                    MetricView(value: highlight.batting.averageLabel, label: L10n.seasonAverageMetricLabel)
                    MetricView(value: "\(highlight.batting.hits)", label: L10n.homePlayerHitsLabel)
                    MetricView(value: "\(highlight.batting.hr)", label: L10n.homePlayerHomeRunsLabel)
                    MetricView(value: highlight.batting.opsLabel, label: L10n.homePlayerOpsLabel)
                }
            }
            .accessibilityIdentifier("playerHighlight")
        } header: {
            Text(L10n.homePlayerSectionTitle)
        }
    }
}
