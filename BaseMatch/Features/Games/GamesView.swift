import SwiftUI

struct GamesView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appColors) private var colors

    @State private var path = NavigationPath()
    @State private var selectedDate = Date().dateKey
    @State private var focusedMonth = Date().monthKey

    private var gameCountsByDate: [Date: Int] {
        store.games.reduce(into: [:]) { counts, game in
            counts[game.date.dateKey, default: 0] += 1
        }
    }

    private var selectedGames: [Game] {
        store.games
            .filter { $0.date.dateKey == selectedDate }
            .sorted { $0.createdAt < $1.createdAt }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    CalendarCard(
                        month: focusedMonth,
                        selectedDate: selectedDate,
                        gameCountsByDate: gameCountsByDate,
                        onSelect: { selectedDate = $0 },
                        onChangeMonth: changeMonth,
                        onSelectMonth: jumpToMonth
                    )

                    SelectedDateGameSection(
                        selectedDate: selectedDate,
                        games: selectedGames
                    )
                }
                .screenContentPadding()
            }
            .appScreenBackground()
            .navigationTitle(L10n.recordTitle)
            // .large だとツールバーの「+」がタイトルの上へ浮くため、標準の同一行配置にする。
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: GameRoute.self) { $0.destination() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        path.append(GameRoute.create(date: selectedDate))
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(L10n.addGameButton)
                }
            }
        }
        .opensCreatedGame(in: $path)
    }

    private func changeMonth(by offset: Int) {
        let calendar = Calendar.current
        guard let next = calendar.date(byAdding: .month, value: offset, to: focusedMonth) else {
            return
        }
        focusedMonth = next.monthKey
        selectedDate = initialSelection(in: focusedMonth)
    }

    private func jumpToMonth(_ month: Date) {
        withAnimation(.smooth) {
            focusedMonth = month.monthKey
            selectedDate = initialSelection(in: focusedMonth)
        }
    }

    private func initialSelection(in month: Date) -> Date {
        CalendarSelection.initialDate(
            inMonthStartingAt: month,
            today: Date(),
            gameDays: gameCountsByDate.keys
        )
    }
}

private struct CalendarCard: View {
    let month: Date
    let selectedDate: Date
    let gameCountsByDate: [Date: Int]
    let onSelect: (Date) -> Void
    let onChangeMonth: (Int) -> Void
    let onSelectMonth: (Date) -> Void

    var body: some View {
        VStack(spacing: Spacing.md) {
            CalendarMonthHeader(
                month: month,
                onPrevious: { onChangeMonth(-1) },
                onNext: { onChangeMonth(1) },
                onSelect: onSelectMonth
            )

            CalendarMonthGrid(
                month: month,
                selectedDate: selectedDate,
                gameCountsByDate: gameCountsByDate,
                onSelect: onSelect
            )
            .id(month)
            .transition(.opacity)
        }
        .cardStyle()
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    onChangeMonth(value.translation.width < 0 ? 1 : -1)
                }
        )
        .animation(.smooth, value: month)
    }
}

private struct CalendarMonthHeader: View {
    @Environment(\.appColors) private var colors
    @Environment(\.locale) private var locale

    let month: Date
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onSelect: (Date) -> Void

    @State private var isPickerPresented = false

    // 表示言語の切り替えに追従させるため static にしない。
    private var monthFormat: Date.FormatStyle {
        Date.FormatStyle(date: .omitted)
            .year()
            .month(.defaultDigits)
            .locale(locale)
    }

    var body: some View {
        HStack(spacing: Spacing.xs) {
            // 近い月は ＜＞ とスワイプ、遠い月はここから一気に飛ぶ。
            // Apple のカレンダーや DatePicker と同じ組み合わせ。
            Button {
                isPickerPresented = true
            } label: {
                HStack(spacing: Spacing.xxs) {
                    Text(month.formatted(monthFormat))
                        .font(.title2.bold())
                        .foregroundStyle(colors.onSurface)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)

                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(colors.primary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: Layout.minTapTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.selectMonthTitle)
            .accessibilityIdentifier("monthHeader")

            Spacer(minLength: 0)

            monthButton(systemImage: "chevron.left", label: L10n.previousMonthTooltip, action: onPrevious)
            monthButton(systemImage: "chevron.right", label: L10n.nextMonthTooltip, action: onNext)
        }
        .sheet(isPresented: $isPickerPresented) {
            MonthPickerSheet(month: month, onSelect: onSelect)
        }
    }

    private func monthButton(
        systemImage: String,
        label: LocalizedStringResource,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(colors.primary)
                .frame(width: Layout.minTapTarget, height: Layout.minTapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

private struct CalendarMonthGrid: View {
    @Environment(\.appColors) private var colors
    @Environment(\.locale) private var locale

    let month: Date
    let selectedDate: Date
    let gameCountsByDate: [Date: Int]
    let onSelect: (Date) -> Void

    /// グリッドが日曜始まり固定のため、日曜始まりで並ぶ標準シンボルをそのまま使う。
    private var weekdayLabels: [String] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.veryShortStandaloneWeekdaySymbols
    }

    /// 日曜始まりの 7 列に揃えるため、前後の空きは nil で埋める。
    private var days: [Date?] {
        let calendar = Calendar.current
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }

        let leadingBlanks = calendar.component(.weekday, from: month) - 1
        var cells: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for day in range {
            cells.append(calendar.date(byAdding: .day, value: day - 1, to: month))
        }
        let trailingBlanks = (7 - cells.count % 7) % 7
        cells.append(contentsOf: Array(repeating: nil, count: trailingBlanks))
        return cells
    }

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            HStack(spacing: 0) {
                ForEach(Array(weekdayLabels.enumerated()), id: \.offset) { index, label in
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(Self.weekdayColor(index, colors: colors))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, Spacing.xxs)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.xxs), count: 7),
                spacing: Spacing.xxs
            ) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        CalendarDayCell(
                            day: day,
                            gameCount: gameCountsByDate[day] ?? 0,
                            isSelected: day == selectedDate,
                            onTap: { onSelect(day) }
                        )
                    } else {
                        Color.clear.frame(minHeight: Layout.minTapTarget)
                    }
                }
            }
        }
    }

    static func weekdayColor(_ index: Int, colors: AppColors) -> Color {
        colors.weekdayColor(index, default: colors.onSurfaceVariant)
    }
}

private struct CalendarDayCell: View {
    @Environment(\.appColors) private var colors

    let day: Date
    let gameCount: Int
    let isSelected: Bool
    let onTap: () -> Void

    private var isToday: Bool { day == Date().dateKey }
    private var weekdayIndex: Int { Calendar.current.component(.weekday, from: day) - 1 }

    private var foreground: Color {
        if isSelected { return colors.onPrimary }
        if isToday { return colors.primary }
        return colors.weekdayColor(weekdayIndex, default: colors.onSurface)
    }

    private var dotCount: Int { min(gameCount, 3) }

    /// 今日は色だけで示しているため、読み上げでも伝える。
    private var accessibilityValue: String {
        var parts: [String] = []
        if isToday { parts.append(String(localized: L10n.todayLabel)) }
        if gameCount > 0 { parts.append(String(localized: L10n.seasonGamesCount(gameCount))) }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Spacing.xxs) {
                Text("\(Calendar.current.component(.day, from: day))")
                    .font(.body)
                    .monospacedDigit()
                    .fontWeight(isToday || isSelected ? .semibold : .regular)
                    .foregroundStyle(foreground)
                    .frame(minWidth: 34, minHeight: 34)
                    .background {
                        if isSelected {
                            Circle().fill(colors.primary)
                        }
                    }

                HStack(spacing: Spacing.xxs) {
                    ForEach(0..<dotCount, id: \.self) { _ in
                        Circle()
                            .fill(colors.primary)
                            .frame(width: Spacing.xxs, height: Spacing.xxs)
                    }
                }
                .frame(height: Spacing.xxs)
            }
            .frame(maxWidth: .infinity, minHeight: Layout.minTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
        .accessibilityLabel(day.slashDateLabel)
        .accessibilityValue(accessibilityValue)
    }
}

private struct SelectedDateGameSection: View {
    @Environment(AppStore.self) private var store
    @Environment(\.appColors) private var colors
    @Environment(\.locale) private var locale

    let selectedDate: Date
    let games: [Game]

    @State private var gameToDelete: Game?

    // 表示言語の切り替えに追従させるため static にしない。
    private var dayFormat: Date.FormatStyle {
        Date.FormatStyle(date: .omitted)
            .year()
            .month(.defaultDigits)
            .day()
            .locale(locale)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    SectionHeaderBar(title: L10n.selectedDateGamesTitle)

                    Text(selectedDate.formatted(dayFormat))
                        .font(.footnote)
                        .foregroundStyle(colors.onSurfaceVariant)
                }

                Spacer(minLength: 0)

                if !games.isEmpty {
                    CountBadge(count: games.count)
                }
            }

            if games.isEmpty {
                ContentUnavailableView {
                    Label(L10n.noGamesOnSelectedDate, systemImage: "calendar")
                        .symbolRenderingMode(.hierarchical)
                }
                .frame(maxWidth: .infinity)
            } else {
                ForEach(games) { game in
                    NavigationLink(value: GameRoute.detail(gameId: game.id)) {
                        GameRecordCard(game: game, title: cardTitle(for: game))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("gameCard")
                    .contextMenu {
                        Button(L10n.deleteButton, systemImage: "trash", role: .destructive) {
                            gameToDelete = game
                        }
                    }
                }
            }
        }
        .animation(.smooth, value: selectedDate)
        .confirmationDialog(
            L10n.deleteGameTitle,
            isPresented: .isPresent($gameToDelete),
            titleVisibility: .visible
        ) {
            Button(L10n.deleteButton, role: .destructive) {
                if let target = gameToDelete {
                    store.deleteGame(id: target.id)
                }
                gameToDelete = nil
            }
            Button(L10n.cancelButton, role: .cancel) { gameToDelete = nil }
        } message: {
            Text(L10n.deleteGameMessage)
        }
    }

    private func cardTitle(for game: Game) -> String {
        "\(store.teamName(for: game)) vs \(game.awayTeamName)"
    }
}

/// 年と月だけを選ぶホイール。
/// `DatePicker` の .wheel は日まで含んでしまうため、Picker を2つ並べる。
private struct MonthPickerSheet: View {
    @Environment(\.appColors) private var colors
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss

    let month: Date
    let onSelect: (Date) -> Void

    @State private var year: Int
    @State private var monthNumber: Int

    init(month: Date, onSelect: @escaping (Date) -> Void) {
        self.month = month
        self.onSelect = onSelect
        let components = Calendar.current.dateComponents([.year, .month], from: month)
        _year = State(initialValue: components.year ?? 2026)
        _monthNumber = State(initialValue: components.month ?? 1)
    }

    /// 記録アプリなので未来は翌年まで、過去は10年前まで見られれば足りる。
    private var years: [Int] {
        let current = Calendar.current.component(.year, from: Date())
        return Array((current - 10)...(current + 1))
    }

    private func monthLabel(_ number: Int) -> String {
        var components = DateComponents()
        components.year = year
        components.month = number
        guard let date = Calendar.current.date(from: components) else { return "\(number)" }
        return date.formatted(
            Date.FormatStyle(date: .omitted).month(.wide).locale(locale)
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Picker("", selection: $year) {
                        ForEach(years, id: \.self) { value in
                            Text(String(value)).tag(value)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)

                    Picker("", selection: $monthNumber) {
                        ForEach(1...12, id: \.self) { value in
                            Text(monthLabel(value)).tag(value)
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(maxWidth: .infinity)
                }
                .labelsHidden()

                Button {
                    let today = Date()
                    let components = Calendar.current.dateComponents([.year, .month], from: today)
                    year = components.year ?? year
                    monthNumber = components.month ?? monthNumber
                } label: {
                    Label(L10n.jumpToTodayButton, systemImage: "location")
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.bottom, Spacing.xs)
            }
            .navigationTitle(L10n.selectMonthTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.cancelButton) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.doneButton) {
                        var components = DateComponents()
                        components.year = year
                        components.month = monthNumber
                        if let date = Calendar.current.date(from: components) {
                            onSelect(date.monthKey)
                        }
                        dismiss()
                    }
                    .accessibilityIdentifier("confirmMonth")
                }
            }
        }
        .presentationDetents([.medium])
    }
}

extension Date {
    /// カレンダーの基準となる、その月の 1 日 0 時。
    var monthKey: Date {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: self)
        return calendar.date(from: components) ?? dateKey
    }
}
