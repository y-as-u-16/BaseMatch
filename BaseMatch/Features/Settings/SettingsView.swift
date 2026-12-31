import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(AppSettings.self) private var settings
    @Environment(AdsGate.self) private var adsGate
    @Environment(AdFreeStore.self) private var adFreeStore
    @Environment(\.dismiss) private var dismiss

    @State private var isCreateTeamPresented = false
    @State private var teamForNewPlayer: MyTeam?
    @State private var playerToDelete: Player?
    @State private var teamToRename: MyTeam?
    @State private var teamToDelete: MyTeam?
    @State private var playerToRename: Player?
    @State private var hasAdPrivacyError = false
    @State private var alertMessage: LocalizedStringResource?
    @State private var bannerAd = BannerAdLoader()
    @State private var adFreePresentation = AdFreePresentation()

    private var canDeleteMyTeam: Bool {
        store.myTeams.count > 1
    }

    var body: some View {
        @Bindable var settings = settings

        return List {
            Section {
                ForEach(store.myTeams) { team in
                    MyTeamRow(team: team) {
                        alertMessage = failureMessage { try store.setDefaultMyTeam(id: team.id) }
                    }
                    .contextMenu {
                        Button(L10n.renameMyTeamAction, systemImage: "pencil") {
                            teamToRename = team
                        }
                        .accessibilityIdentifier("renameTeam")

                        if canDeleteMyTeam {
                            Button(L10n.deleteButton, systemImage: "trash", role: .destructive) {
                                teamToDelete = team
                            }
                            .accessibilityIdentifier("deleteTeam")
                        }
                    }
                }

                Button {
                    isCreateTeamPresented = true
                } label: {
                    Label(L10n.addMyTeamButton, systemImage: "plus")
                        .foregroundStyle(Color.accentColor)
                }
            } header: {
                Text(L10n.settingsMyTeamSection)
            } footer: {
                if store.myTeams.isEmpty {
                    Text(L10n.settingsMyTeamEmpty)
                } else {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text(L10n.setDefaultMyTeamHint)
                        if !canDeleteMyTeam {
                            Text(L10n.deleteMyTeamLastHint)
                        }
                    }
                }
            }

            ForEach(store.myTeams) { team in
                Section {
                    ForEach(store.players(myTeamId: team.id)) { player in
                        PlayerRow(player: player)
                            .contextMenu {
                                Button(L10n.renamePlayerAction, systemImage: "pencil") {
                                    playerToRename = player
                                }
                                .accessibilityIdentifier("renamePlayer")

                                if !player.isDefault {
                                    Button(L10n.setDefaultPlayerAction, systemImage: "star") {
                                        alertMessage = failureMessage {
                                            try store.setDefaultPlayer(id: player.id, myTeamId: team.id)
                                        }
                                    }
                                    .accessibilityIdentifier("setDefaultPlayer")
                                }

                                Button(L10n.deleteButton, systemImage: "trash", role: .destructive) {
                                    playerToDelete = player
                                }
                                .accessibilityIdentifier("deletePlayer")
                            }
                    }

                    Button {
                        teamForNewPlayer = team
                    } label: {
                        Label(L10n.addPlayerButton, systemImage: "person.badge.plus")
                            .foregroundStyle(Color.accentColor)
                    }
                } header: {
                    Text("\(team.name) — \(String(localized: L10n.playerSectionTitle))")
                } footer: {
                    if store.players(myTeamId: team.id).isEmpty {
                        Text(L10n.playerEmptyHint)
                    } else {
                        Text(L10n.setDefaultPlayerHint)
                    }
                }
            }

            Section(L10n.settingsAppearanceSection) {
                Picker(L10n.settingsLanguage, selection: $settings.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.label).tag(language)
                    }
                }

                Picker(L10n.settingsTheme, selection: $settings.theme) {
                    ForEach(AppThemeMode.allCases) { theme in
                        Text(theme.label).tag(theme)
                    }
                }
            }

            adsSection

            // App Review Guideline 5.1.1(i) がアプリ内からのアクセスを必須としている。
            Section(L10n.settingsAboutSection) {
                Link(destination: L10n.privacyPolicyURL) {
                    HStack {
                        Label(L10n.settingsPrivacyPolicy, systemImage: "hand.raised")
                            .foregroundStyle(.primary)
                        Spacer(minLength: Spacing.xs)
                        Image(systemName: "arrow.up.right")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }

                LabeledContent {
                    Text(Self.appVersion)
                } label: {
                    Text(L10n.settingsVersion)
                }
            }

            BannerAdSection(loader: bannerAd)
        }
        .listStyle(.insetGrouped)
        .loadsBannerAd(bannerAd)
        .task(id: adFreeStore.allowsAds) { await adsGate.refreshPrivacyOptions() }
        .adFreePresentation($adFreePresentation, store: adFreeStore)
        .alert(L10n.settingsAdPrivacyError, isPresented: $hasAdPrivacyError) {}
        .messageAlert($alertMessage)
        // LocalizedStringResource のまま渡すと、表示中に言語を変えても見出しだけ更新されない。
        .navigationTitle(String(localized: L10n.settingsTitle))
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(L10n.doneButton) { dismiss() }
            }
        }
        .sheet(isPresented: $isCreateTeamPresented) {
            CreateMyTeamSheet()
        }
        .sheet(item: $teamForNewPlayer) { team in
            CreatePlayerSheet(myTeamId: team.id)
        }
        .sheet(item: $teamToRename) { team in
            RenameSheet(
                title: L10n.renameMyTeamTitle,
                fieldLabel: L10n.myTeamNameLabel,
                requiredMessage: L10n.myTeamNameRequired,
                currentName: team.name
            ) { newName in
                try store.renameMyTeam(id: team.id, name: newName)
            }
        }
        .sheet(item: $playerToRename) { player in
            RenameSheet(
                title: L10n.renamePlayerTitle,
                fieldLabel: L10n.playerNameLabel,
                requiredMessage: L10n.playerNameRequired,
                currentName: player.name
            ) { newName in
                try store.renamePlayer(id: player.id, name: newName, myTeamId: player.myTeamId)
            }
        }
        .confirmationDialog(
            L10n.deleteMyTeamTitle,
            isPresented: .isPresent($teamToDelete),
            titleVisibility: .visible
        ) {
            Button(L10n.deleteButton, role: .destructive) {
                if let target = teamToDelete {
                    alertMessage = failureMessage { try store.deleteMyTeam(id: target.id) }
                }
                teamToDelete = nil
            }
            Button(L10n.cancelButton, role: .cancel) { teamToDelete = nil }
        } message: {
            Text(L10n.deleteMyTeamMessage)
        }
        .confirmationDialog(
            L10n.deletePlayerTitle,
            isPresented: .isPresent($playerToDelete),
            titleVisibility: .visible
        ) {
            Button(L10n.deleteButton, role: .destructive) {
                if let target = playerToDelete {
                    alertMessage = failureMessage { try store.deletePlayer(id: target.id) }
                }
                playerToDelete = nil
            }
            Button(L10n.cancelButton, role: .cancel) { playerToDelete = nil }
        } message: {
            Text(L10n.deletePlayerMessage)
        }
    }

    private var adsSection: some View {
        Section(L10n.settingsAdsSection) {
            AdFreeSettingsRows(store: adFreeStore, presentation: $adFreePresentation)

            if adsGate.showsPrivacyOptions {
                Button(action: showAdPrivacyOptions) {
                    Text(L10n.settingsAdPrivacy)
                        .foregroundStyle(.primary)
                }
                .accessibilityIdentifier("adPrivacyOptions")
            }
        }
    }

    private func showAdPrivacyOptions() {
        Task {
            do {
                try await adsGate.presentPrivacyOptions()
            } catch {
                hasAdPrivacyError = true
            }
        }
    }

    private static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "-"
        return "\(version) (\(build))"
    }
}

private struct PlayerRow: View {

    let player: Player

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Text(player.name)
                .foregroundStyle(.primary)
                .lineLimit(1)

            Spacer(minLength: Spacing.xs)

            if player.isDefault {
                DefaultBadge(title: L10n.defaultPlayerBadge)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .contentShape(.rect)
        .animation(.smooth(duration: 0.25), value: player.isDefault)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(player.isDefault ? [.isSelected] : [])
    }
}

private struct MyTeamRow: View {

    let team: MyTeam
    let onSetDefault: () -> Void

    var body: some View {
        Button(action: onSetDefault) {
            HStack(spacing: Spacing.sm) {
                Label(team.name, systemImage: "shield")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Spacer(minLength: Spacing.xs)

                if team.isDefault {
                    DefaultBadge(title: L10n.defaultMyTeamBadge)
                            .transition(.scale.combined(with: .opacity))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // .disabled は行全体を淡色化してしまい、選択中の行がかえって
        // 使えないように見える。押せるままにして再選択を無視する。
        .allowsHitTesting(!team.isDefault)
        .animation(.smooth(duration: 0.25), value: team.isDefault)
        .sensoryFeedback(.selection, trigger: team.isDefault)
        .accessibilityAddTraits(team.isDefault ? [.isSelected] : [])
        .accessibilityHint(team.isDefault ? "" : L10n.setDefaultMyTeamAccessibility)
    }
}

private struct DefaultBadge: View {
    let title: LocalizedStringResource

    var body: some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}
