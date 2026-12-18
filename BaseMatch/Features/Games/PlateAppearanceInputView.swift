import SwiftUI

struct PlateAppearanceInputView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appColors) private var colors
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private static let topAnchor = "top"

    private let gameId: String?
    private let editRecordId: String?

    @State private var draft = PlateAppearanceDraft(
        batterName: String(localized: L10n.defaultPlayerName)
    )
    @State private var alertMessage: LocalizedStringResource?
    @State private var isPopulated = false
    @State private var savedMessage: LocalizedStringResource?

    init(gameId: String) {
        self.gameId = gameId
        self.editRecordId = nil
    }

    init(editRecordId: String) {
        self.gameId = nil
        self.editRecordId = editRecordId
    }

    private var isEditMode: Bool { editRecordId != nil }

    /// 縦持ちの横並びだと、この大きさから「保存して次へ」が折り返す。
    /// 横持ちは高さが足りず幅が余るため、縦に積まない。
    private var isStackedSaveBar: Bool {
        dynamicTypeSize >= .xxLarge && verticalSizeClass != .compact
    }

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
        .appScreenBackground()
        .onAppear(perform: populateIfNeeded)
        .alert(alertMessage ?? "", isPresented: isAlertPresented) {
            Button(L10n.cancelButton, role: .cancel) {}
        }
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
            formContent
                .safeAreaInset(edge: .bottom) { saveBar(scrollProxy: proxy) }
        }
    }

    private var formContent: some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                summaryHeader
                    .id(Self.topAnchor)
                batterCard
                resultSection(
                    title: L10n.hitSectionTitle,
                    options: PlateAppearanceResultOption.hitOptions,
                    tint: colors.primary
                )
                // 四球はよく出るのに、アウトの 8 個の下だとスクロールしないと押せないため上に置く。
                resultSection(
                    title: L10n.onBaseSectionTitle,
                    options: PlateAppearanceResultOption.onBaseOptions,
                    tint: colors.gold,
                    selectedForeground: colors.onGold
                )
                resultSection(
                    title: L10n.outSectionTitle,
                    options: PlateAppearanceResultOption.outOptions,
                    tint: colors.lossColor
                )
            }
            .screenContentPadding()
        }
        .scrollDismissesKeyboard(.interactively)
        .appScreenBackground()
    }

    private var isAlertPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    private var summaryHeader: some View {
        PrimaryPanel {
            VStack(spacing: Spacing.xxs) {
                if let selected = draft.selected {
                    Text(selected.detail.localizedLabel)
                        .font(.title2.weight(.bold))
                        .fontDesign(.rounded)
                        .foregroundStyle(colors.onDark)
                        .contentTransition(.opacity)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    Text(L10n.selectPlateAppearanceResultMessage)
                        .font(.subheadline)
                        .foregroundStyle(colors.onDarkVariant)
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                }

                Text(L10n.plateAppearanceSummary(
                    draft.inning,
                    String(localized: draft.selected?.detail.localizedLabel ?? L10n.notSelectedLabel),
                    draft.rbi
                ))
                .font(.footnote)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(colors.onDarkVariant)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
        }
        .animation(.smooth, value: draft.selected)
        .animation(.smooth, value: draft.inning)
        .animation(.smooth, value: draft.rbi)
    }

    private var batterCard: some View {
        VStack(spacing: Spacing.sm) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: "person")
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(colors.primary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(L10n.batterNameLabel)
                        .font(.caption)
                        .foregroundStyle(colors.onSurfaceVariant)

                    TextField(String(localized: L10n.batterNameLabel), text: $draft.batterName)
                        .font(.body)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                PlayerPickerMenu(candidates: candidates) { draft.batterName = $0 }
            }
            .padding(.vertical, Spacing.xxs)

            Divider()

            CounterRow(
                label: L10n.inningLabel,
                valueLabel: L10n.inningsShort(draft.inning),
                onDecrease: { draft.inning = max(1, draft.inning - 1) },
                onIncrease: { draft.inning = min(99, draft.inning + 1) }
            )

            CounterRow(
                label: L10n.rbiLabel,
                valueLabel: "\(draft.rbi)",
                onDecrease: { draft.decreaseRBI() },
                onIncrease: { draft.rbi = min(99, draft.rbi + 1) }
            )
        }
        .cardStyle()
    }

    private func resultSection(
        title: LocalizedStringResource,
        options: [PlateAppearanceResultOption],
        tint: Color,
        selectedForeground: Color? = nil
    ) -> some View {
        AppSection(title: title) {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 100), spacing: Spacing.xs)],
                spacing: Spacing.xs
            ) {
                ForEach(options) { option in
                    SelectionChip(
                        title: option.detail.localizedLabel,
                        systemImage: option.detail.systemImage,
                        tint: tint,
                        selectedForeground: selectedForeground,
                        isSelected: draft.selected == option,
                        action: {
                            draft.select(option)
                            savedMessage = nil
                        }
                    )
                    .accessibilityIdentifier("chip-\(option.detail.rawValue)")
                }
            }
        }
    }

    private func saveBar(scrollProxy: ScrollViewProxy) -> some View {
        VStack(spacing: Spacing.xs) {
            if let savedMessage {
                Label {
                    Text(savedMessage)
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(colors.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            }

            if isEditMode {
                saveButton(isProminent: true)
            } else if isStackedSaveBar {
                VStack(spacing: Spacing.xs) { newRecordButtons(scrollProxy: scrollProxy) }
            } else {
                HStack(spacing: Spacing.xs) { newRecordButtons(scrollProxy: scrollProxy) }
            }
        }
        .disabled(draft.selected == nil)
        .appBottomBar()
        .animation(.smooth, value: savedMessage)
    }

    private func saveButton(isProminent: Bool) -> some View {
        ActionButton(
            title: L10n.saveButton,
            systemImage: "checkmark",
            isProminent: isProminent,
            action: save
        )
    }

    @ViewBuilder
    private func newRecordButtons(scrollProxy: ScrollViewProxy) -> some View {
        // 新規入力は続けて何打席も入れる使い方が主なので、「保存して次へ」を主ボタンにする。
        ActionButton(title: L10n.saveAndNextButton, systemImage: "arrow.right", isProminent: true) {
            saveAndNext(scrollProxy: scrollProxy)
        }
        .accessibilityIdentifier("saveAndNext")
        saveButton(isProminent: false)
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

    private func saveAndNext(scrollProxy: ScrollViewProxy) {
        guard let gameId, let result = draft.selected, let name = validatedBatterName() else { return }

        let saved = store.addPlateAppearance(
            gameId: gameId,
            batterName: name,
            resultType: result.type,
            resultDetail: result.detail,
            inning: draft.inning,
            rbi: draft.rbi
        )
        guard saved != nil else {
            alertMessage = store.errorMessage.map { LocalizedStringResource(stringLiteral: $0) }
            return
        }

        draft = draft.next(roster: candidates)

        let message = L10n.plateAppearanceSaved(name, String(localized: result.detail.localizedLabel))
        savedMessage = message
        announce(message)
        withAnimation(.smooth) { scrollProxy.scrollTo(Self.topAnchor, anchor: .top) }
    }

    private func announce(_ message: LocalizedStringResource) {
        var announcement = AttributedString(localized: message)
        // 押したボタンが無効になったときの読み上げに割り込まれないようにする。
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    private func save() {
        guard let selected = draft.selected, let name = validatedBatterName() else { return }

        if let editRecordId {
            store.updatePlateAppearance(
                id: editRecordId,
                batterName: name,
                resultType: selected.type,
                resultDetail: selected.detail,
                inning: draft.inning,
                rbi: draft.rbi
            )
        } else if let gameId {
            store.addPlateAppearance(
                gameId: gameId,
                batterName: name,
                resultType: selected.type,
                resultDetail: selected.detail,
                inning: draft.inning,
                rbi: draft.rbi
            )
        }
        dismiss()
    }
}

