import SwiftUI

struct PitchingInputView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private static let maxCount = 99

    private let gameId: String?
    private let editRecordId: String?

    @State private var pitcherName = String(localized: L10n.defaultPlayerName)
    @State private var outsPitched = 3
    @State private var runs = 0
    @State private var earnedRuns = 0
    @State private var hitsAllowed = 0
    @State private var walks = 0
    @State private var strikeouts = 0
    @State private var homeRunsAllowed = 0
    @State private var alertMessage: LocalizedStringResource?
    @State private var isPopulated = false

    init(gameId: String) {
        self.gameId = gameId
        self.editRecordId = nil
    }

    init(editRecordId: String) {
        self.gameId = nil
        self.editRecordId = editRecordId
    }

    private var isEditMode: Bool { editRecordId != nil }

    private var editingRecord: PitchingAppearance? {
        editRecordId.flatMap { store.pitchingAppearance(id: $0) }
    }

    private var candidates: [String] {
        let targetGameId = gameId ?? editingRecord?.gameId
        let myTeamId = targetGameId.flatMap { store.game(id: $0)?.myTeamId }
        return store.playerNameSuggestions(myTeamId: myTeamId)
    }

    var body: some View {
        Group {
            if isEditMode, editingRecord == nil {
                notFoundBody
            } else {
                formBody
            }
        }
        .navigationTitle(isEditMode ? L10n.editPitchingTitle : L10n.pitchingInputTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear(perform: populateIfNeeded)
        .messageAlert($alertMessage)
    }

    private var notFoundBody: some View {
        VStack {
            if store.isLoaded {
                ContentUnavailableView(L10n.recordNotFound, systemImage: "questionmark.folder")
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var formBody: some View {
        Form {
            Section {
                PlayerNameRow(label: L10n.pitcherNameLabel, name: $pitcherName, candidates: candidates)
            }

            Section {
                CountStepper(
                    label: L10n.pitchingInningsLabel,
                    value: outsPitched,
                    valueText: L10n.inningsFromOuts(outsPitched),
                    // ＋－は 1 回ずつ。1/3 回刻みだと 5 回まで遠い（#60）。
                    onIncrease: outsPitched < PitchingInputRules.maxOuts
                        ? { outsPitched = PitchingInputRules.increasedOuts(outsPitched) } : nil,
                    onDecrease: outsPitched > 1
                        ? { outsPitched = PitchingInputRules.decreasedOuts(outsPitched) } : nil
                )
                .accessibilityIdentifier("inningsStepper")

                LabeledContent {
                    Picker(L10n.extraOutsLabel, selection: extraOuts) {
                        ForEach(PitchingInputRules.extraOutsChoices(outs: outsPitched), id: \.self) { outs in
                            Text(verbatim: "\(outs)").tag(outs)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .fixedSize()
                } label: {
                    Text(L10n.extraOutsLabel)
                }
            }

            Section {
                counter(L10n.runsLabel, runsBinding)
                counter(L10n.earnedRunsLabel, earnedRunsBinding)
                counter(L10n.hitsAllowedLabel, $hitsAllowed)
                counter(L10n.walksAllowedLabel, $walks)
                counter(L10n.strikeoutsLabel, $strikeouts)
                counter(L10n.homeRunsAllowedLabel, $homeRunsAllowed)
            }
        }
        .listSectionSpacing(Spacing.md)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) { Text(L10n.saveButton).fontWeight(.semibold) }
            }
        }
    }

    private func counter(_ label: LocalizedStringResource, _ value: Binding<Int>) -> some View {
        CountStepper(
            label: label,
            value: value.wrappedValue,
            onIncrease: value.wrappedValue < Self.maxCount ? { value.wrappedValue += 1 } : nil,
            onDecrease: value.wrappedValue > 0 ? { value.wrappedValue -= 1 } : nil
        )
    }

    /// 投球回の端数（1/3 回 = 1 アウト）。
    private var extraOuts: Binding<Int> {
        Binding(
            get: { outsPitched % 3 },
            set: { outsPitched = PitchingInputRules.settingExtraOuts($0, outs: outsPitched) }
        )
    }

    // onChange で連動させると、矛盾した既存記録を開いただけで両方が発火し、値が入れ替わる。
    private var runsBinding: Binding<Int> {
        Binding(
            get: { runs },
            set: { (runs, earnedRuns) = PitchingInputRules.settingRuns($0, earnedRuns: earnedRuns) }
        )
    }

    private var earnedRunsBinding: Binding<Int> {
        Binding(
            get: { earnedRuns },
            set: { (runs, earnedRuns) = PitchingInputRules.settingEarnedRuns($0, runs: runs) }
        )
    }

    private func save() {
        let name = pitcherName.trimmed
        guard !name.isEmpty else {
            alertMessage = L10n.playerNameRequired
            return
        }

        alertMessage = failureMessage {
            if let editRecordId {
                try store.updatePitchingAppearance(
                    id: editRecordId,
                    pitcherName: name,
                    outsPitched: outsPitched,
                    runs: runs,
                    earnedRuns: earnedRuns,
                    hitsAllowed: hitsAllowed,
                    walks: walks,
                    strikeouts: strikeouts,
                    homeRunsAllowed: homeRunsAllowed
                )
            } else if let gameId {
                try store.addPitchingAppearance(
                    gameId: gameId,
                    pitcherName: name,
                    outsPitched: outsPitched,
                    runs: runs,
                    earnedRuns: earnedRuns,
                    hitsAllowed: hitsAllowed,
                    walks: walks,
                    strikeouts: strikeouts,
                    homeRunsAllowed: homeRunsAllowed
                )
            }
        }
        guard alertMessage == nil else { return }
        dismiss()
    }

    private func populateIfNeeded() {
        guard !isPopulated else { return }

        guard let record = editingRecord else {
            // 新規入力はデフォルト選手から始める。毎回選び直させない。
            if let name = defaultName {
                isPopulated = true
                pitcherName = name
            }
            return
        }

        isPopulated = true
        pitcherName = record.pitcherName
        outsPitched = record.outsPitched
        runs = record.runs
        earnedRuns = record.earnedRuns
        hitsAllowed = record.hitsAllowed
        walks = record.walks
        strikeouts = record.strikeouts
        homeRunsAllowed = record.homeRunsAllowed
    }

    private var defaultName: String? {
        let myTeamId = gameId.flatMap { store.game(id: $0)?.myTeamId }
        return store.defaultPlayerName(myTeamId: myTeamId)
    }
}
