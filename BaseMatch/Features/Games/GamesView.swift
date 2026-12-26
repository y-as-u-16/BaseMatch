import SwiftUI

struct GamesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.locale) private var locale

    @State private var path = NavigationPath()
    @State private var selectedDate = Date().dateKey
    @State private var gameToDelete: Game?
    @State private var alertMessage: LocalizedStringResource?
    /// 下に試合の行が続くので、試合が見えなくならない高さに抑え、届いても行が動かないようにする。
    @State private var bannerAd = BannerAdLoader(maxHeight: 50, reservesSpace: true)

    private var resultsByDate: [Date: [GameRecordResult]] {
        Dictionary(grouping: store.games.sorted { $0.createdAt < $1.createdAt }, by: \.date.dateKey)
            .mapValues { games in games.map { GameRecordResult.from(game: $0) } }
    }

    private var selectedGames: [Game] {
        store.games
            .filter { $0.date.dateKey == selectedDate }
            .sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    GameCalendarView(selectedDate: $selectedDate, resultsByDate: resultsByDate)
                        .listRowInsets(EdgeInsets(
                            top: Spacing.xxs, leading: Spacing.xs,
                            bottom: Spacing.xxs, trailing: Spacing.xs
                        ))
                }

                BannerAdSection(loader: bannerAd)

                Section {
                    if selectedGames.isEmpty {
                        Text(L10n.noGamesOnSelectedDate)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(selectedGames, content: gameLink)
                    }
                } header: {
                    Text(selectedDate.gameDayLabel(locale: locale))
                }
            }
            .listSectionSpacing(Spacing.sm)
            .loadsBannerAd(bannerAd)
            .navigationTitle(String(localized: L10n.recordTitle))
            .navigationDestination(for: GameRoute.self) { $0.destination() }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        selectedDate = Date().dateKey
                    } label: {
                        Text(L10n.jumpToTodayButton)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    AddGameButton { path.append(GameRoute.create(date: selectedDate)) }
                }
            }
            .confirmationDialog(
                L10n.deleteGameTitle,
                isPresented: .isPresent($gameToDelete),
                titleVisibility: .visible
            ) {
                Button(L10n.deleteButton, role: .destructive) {
                    if let target = gameToDelete {
                        alertMessage = failureMessage { try store.deleteGame(id: target.id) }
                    }
                    gameToDelete = nil
                }
                Button(L10n.cancelButton, role: .cancel) { gameToDelete = nil }
            } message: {
                Text(L10n.deleteGameMessage)
            }
            .messageAlert($alertMessage)
        }
        .opensCreatedGame(in: $path)
    }

    private func gameLink(_ game: Game) -> some View {
        NavigationLink(value: GameRoute.detail(gameId: game.id)) {
            GameRow(game: game, teamName: store.rowTeamName(for: game), detail: .location)
        }
        .accessibilityIdentifier("gameCard")
        .swipeActions { deleteButton(for: game) }
        .contextMenu { deleteButton(for: game) }
    }

    /// 確認の前に行が消えて見えるのを避けるため、role は付けず色だけ合わせる。
    private func deleteButton(for game: Game) -> some View {
        Button(L10n.deleteButton, systemImage: "trash") { gameToDelete = game }
            .tint(.red)
    }
}
