import SwiftUI

struct PlateAppearanceInputView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let topAnchor = "top"
    private static let maxCount = 99

    private let gameId: String?
    private let editRecordId: String?

    @State private var draft = PlateAppearanceDraft(
        batterName: String(localized: L10n.defaultPlayerName)
    )
    @State private var alertMessage: LocalizedStringResource?
    @State private var isPopulated = false
    @State private var savedMessage: LocalizedStringResource?
    @State private var savedCount = 0
    @FocusState private var isNameFocused: Bool

    init(gameId: String) {
        self.gameId = gameId
        self.editRecordId = nil
    }

    init(editRecordId: String) {
        self.gameId = nil
        self.editRecordId = editRecordId
    }

    private var isEditMode: Bool { editRecordId != nil }

    private var editingRecord: PlateAppearance? {
        editRecordId.flatMap { store.plateAppearance(id: $0) }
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
        .navigationTitle(isEditMode ? L10n.editPlateAppearanceTitle : L10n.plateAppearanceInputTitle)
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
        ScrollViewReader { proxy in
            Form {
                if let savedMessage {
                    savedLabel(savedMessage).id(Self.topAnchor)
                }

                Section {
                    PlayerNameRow(label: L10n.batterNameLabel, name: $draft.batterName, candidates: candidates)
                        .focused($isNameFocused)
                    inningStepper
                    rbiStepper
                }

                resultSection(title: L10n.hitSectionTitle, options: PlateAppearanceResultOption.hitOptions)
                // 四球はよく出るのに、アウトの 8 個の下だと探しにくいため上に置く。
                resultSection(title: L10n.onBaseSectionTitle, options: PlateAppearanceResultOption.onBaseOptions)
                resultSection(title: L10n.outSectionTitle, options: PlateAppearanceResultOption.outOptions)
            }
            .listSectionSpacing(Spacing.xs)
            .scrollDismissesKeyboard(.interactively)
            .toolbar { saveItems() }
            .task(id: savedCount) {
                guard savedCount > 0 else { return }
                // 表示が増えた後の高さで合わせないと、大きい文字では上のバーに隠れる。
                try? await Task.sleep(for: .milliseconds(100))
                withAnimation(.smooth) { proxy.scrollTo(Self.topAnchor, anchor: .top) }
            }
        }
    }

    /// 見出しに置くと scrollTo が効かず、大きい文字で上のバーに隠れるため、独立した行にする。
    private func savedLabel(_ message: LocalizedStringResource) -> some View {
        Section {
            Label {
                Text(message)
            } icon: {
                Image(systemName: "checkmark.circle.fill")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.accentColor)
            .listRowBackground(Color.clear)
        }
    }

    private var inningStepper: some View {
        CountStepper(
            label: L10n.inningLabel,
            value: draft.inning,
            onIncrease: draft.inning < Self.maxCount ? { draft.inning += 1 } : nil,
            onDecrease: draft.inning > 1 ? { draft.inning -= 1 } : nil
        )
        .accessibilityIdentifier("inningStepper")
    }

    private var rbiStepper: some View {
        CountStepper(
            label: L10n.rbiLabel,
            value: draft.rbi,
            onIncrease: draft.rbi < Self.maxCount ? { draft.rbi += 1 } : nil,
            onDecrease: draft.rbi > draft.minimumRBI ? { draft.decreaseRBI() } : nil
        )
        .accessibilityIdentifier("rbiStepper")
    }

    private func resultSection(
        title: LocalizedStringResource,
        options: [PlateAppearanceResultOption]
    ) -> some View {
        let columnCount = dynamicTypeSize.isAccessibilitySize ? 2 : 4

        return Section {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: columnCount),
                spacing: Spacing.xs
            ) {
                ForEach(options) { option in
                    ResultButton(detail: option.detail, isSelected: draft.selected == option) {
                        draft.select(option)
                        // 下のボタンはキーボードに隠れるため、結果を選んだら閉じる。
                        isNameFocused = false
                    }
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } header: {
            Text(title)
        }
    }

    @ToolbarContentBuilder
    private func saveItems() -> some ToolbarContent {
        if isEditMode {
            ToolbarItem(placement: .confirmationAction) {
                Button(action: save) { Text(L10n.saveButton).fontWeight(.semibold) }
                    .disabled(draft.selected == nil)
            }
        } else {
            ToolbarItem(placement: .bottomBar) {
                Button(action: save) { Text(L10n.saveButton) }
                    .disabled(draft.selected == nil)
            }
            bottomBarSpacer
            // 新規入力は続けて何打席も入れる使い方が主なので、「保存して次へ」を主ボタンにする。
            ToolbarItem(placement: .bottomBar) {
                Button {
                    saveAndNext()
                } label: {
                    Text(L10n.saveAndNextButton).fontWeight(.semibold)
                }
                .primaryActionStyle()
                .disabled(draft.selected == nil)
                .accessibilityIdentifier("saveAndNext")
            }
        }
    }

    private func populateIfNeeded() {
        guard !isPopulated else { return }

        if isEditMode {
            guard let record = editingRecord else { return }
            isPopulated = true
            draft.batterName = record.batterName
            draft.inning = record.inning ?? 1
            draft.rbi = record.rbi ?? 0
            draft.selected = PlateAppearanceResultOption.all.first { $0.detail == record.resultDetail }
            return
        }

        isPopulated = true
        draft.inning = gameId.flatMap { store.lastRecordedInning(gameId: $0) } ?? 1
        // 新規入力はデフォルト選手から始める。毎回選び直させない。
        if let name = defaultName {
            draft.batterName = name
        }
    }

    private var defaultName: String? {
        let myTeamId = gameId.flatMap { store.game(id: $0)?.myTeamId }
        return store.defaultPlayerName(myTeamId: myTeamId)
    }

    private func validatedBatterName() -> String? {
        let name = draft.batterName.trimmed
        guard !name.isEmpty else {
            alertMessage = L10n.playerNameRequired
            return nil
        }
        return name
    }

    private func saveAndNext() {
        guard let gameId, let result = draft.selected, let name = validatedBatterName() else { return }

        alertMessage = failureMessage {
            try store.addPlateAppearance(
                gameId: gameId,
                batterName: name,
                resultType: result.type,
                resultDetail: result.detail,
                inning: draft.inning,
                rbi: draft.rbi
            )
        }
        guard alertMessage == nil else { return }

        draft = draft.next(roster: candidates)

        let message = L10n.plateAppearanceSaved(name, String(localized: result.detail.localizedLabel))
        savedMessage = message
        savedCount += 1
        announce(message)
    }

    private func announce(_ message: LocalizedStringResource) {
        var announcement = AttributedString(localized: message)
        // 押したボタンが無効になったときの読み上げに割り込まれないようにする。
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    private func save() {
        guard let selected = draft.selected, let name = validatedBatterName() else { return }

        alertMessage = failureMessage {
            if let editRecordId {
                try store.updatePlateAppearance(
                    id: editRecordId,
                    batterName: name,
                    resultType: selected.type,
                    resultDetail: selected.detail,
                    inning: draft.inning,
                    rbi: draft.rbi
                )
            } else if let gameId {
                try store.addPlateAppearance(
                    gameId: gameId,
                    batterName: name,
                    resultType: selected.type,
                    resultDetail: selected.detail,
                    inning: draft.inning,
                    rbi: draft.rbi
                )
            }
        }
        guard alertMessage == nil else { return }
        dismiss()
    }
}

private struct ResultButton: View {
    let detail: PlateAppearanceResultDetail
    let isSelected: Bool
    let action: () -> Void

    @ScaledMetric(relativeTo: .title2) private var minHeight: CGFloat = 54

    private var shortLabel: String { String(localized: detail.shortLabel) }
    private var fullLabel: String { String(localized: detail.localizedLabel) }

    /// 日本語は略号を使わないため、名称だけを1行で出す。
    private var hasAbbreviation: Bool { shortLabel != fullLabel }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                if hasAbbreviation {
                    Text(shortLabel)
                        .scoreFont(23)
                    Text(fullLabel)
                        .font(.caption2)
                } else {
                    Text(fullLabel)
                        .font(.headline)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, Spacing.xxs)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .foregroundStyle(isSelected ? Color(.systemBackground) : .primary)
            .background(
                isSelected ? Color.accentColor : Color(.secondarySystemGroupedBackground),
                in: .rect(cornerRadius: Radius.button, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected) { _, selected in selected }
        .accessibilityLabel(fullLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("chip-\(detail.rawValue)")
    }
}
