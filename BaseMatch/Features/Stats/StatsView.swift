import SwiftUI

struct StatsView: View {
    @Environment(AppStore.self) private var store

    @Binding var selection: AppTab
    @State private var category: StatsCategory = .batting
    @State private var period: StatsPeriod = .all
    @State private var playerFilter: String?

    /// 記録に出てくる選手名。絞り込みの選択肢。
    private var recordedPlayerNames: [String] {
        let names = store.plateAppearances.map(\.batterName)
            + store.pitchingAppearances.map(\.pitcherName)
        return Array(Set(names)).sorted()
    }

    private var hasAnyRecord: Bool {
        !store.plateAppearances.isEmpty || !store.pitchingAppearances.isEmpty
    }

    var body: some View {
        NavigationStack {
            Group {
                if hasAnyRecord {
                    content
                } else {
                    EmptyStateView(
                        systemImage: "baseball",
                        title: L10n.statsEmptyTitle,
                        subtitle: L10n.statsEmptyMessage,
                        actionLabel: L10n.statsEmptyCta
                    ) {
                        selection = .record
                    }
                }
            }
            .navigationTitle(String(localized: L10n.statsTitle))
            .toolbar {
                if hasAnyRecord {
                    ToolbarItem(placement: .topBarTrailing) {
                        StatsFilterMenu(
                            period: $period,
                            playerFilter: $playerFilter,
                            months: availableMonths(store.games),
                            playerNames: recordedPlayerNames
                        )
                    }
                }
            }
        }
    }

    private var content: some View {
        let stats = periodStats(
            games: store.games,
            plateAppearances: store.plateAppearances,
            pitchingAppearances: store.pitchingAppearances,
            period: period
        )

        return List {
            Section {
                Picker(L10n.statsCategoryLabel, selection: $category) {
                    Text(L10n.battingStatsTitle).tag(StatsCategory.batting)
                    Text(L10n.pitchingStatsTitle).tag(StatsCategory.pitching)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } footer: {
                if let filterSummary {
                    Text(filterSummary)
                }
            }

            switch category {
            case .batting:
                battingSections(stats.batting.filter { isIncluded($0.playerName) })
            case .pitching:
                pitchingSections(stats.pitching.filter { isIncluded($0.playerName) })
            }
        }
        .listSectionSpacing(Spacing.md)
    }

    private func isIncluded(_ playerName: String) -> Bool {
        playerFilter == nil || playerName == playerFilter
    }

    /// 絞り込みはメニューの中に隠れるため、効いている条件を画面にも出す。
    private var filterSummary: String? {
        var parts: [String] = []
        if case let .month(year, month) = period {
            parts.append(String(localized: L10n.statsPeriodMonth(year, month)))
        }
        if let playerFilter { parts.append(playerFilter) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder
    private func battingSections(_ rows: [NamedBattingStats]) -> some View {
        if rows.isEmpty {
            emptySection(L10n.noBattingStatsLabel)
        } else {
            let leaders = BattingLeaders.from(rows)
            LeadersSection(leaders: [
                (L10n.seasonAverageMetricLabel, leaders.average),
                (L10n.statsHomeRunsLabel, leaders.homeRuns),
                (L10n.statsRbiLabel, leaders.rbi),
            ])
            StatsTableSection(
                columns: [
                    .init(label: L10n.seasonAverageMetricLabel, width: 56),
                    .init(label: L10n.statsHitsLabel, width: 36),
                    .init(label: L10n.statsHomeRunsLabel, width: 40),
                    .init(label: L10n.statsRbiLabel, width: 38),
                    .init(label: L10n.statsOpsLabel, width: 56),
                ],
                rows: rows.map { row in
                    .init(playerName: row.playerName, values: [
                        row.stats.averageLabel, "\(row.stats.hits)", "\(row.stats.hr)",
                        "\(row.stats.rbi)", row.stats.opsLabel,
                    ])
                }
            )
        }
    }

    @ViewBuilder
    private func pitchingSections(_ rows: [NamedPitchingStats]) -> some View {
        if rows.isEmpty {
            emptySection(L10n.noPitchingStatsLabel)
        } else {
            let leaders = PitchingLeaders.from(rows)
            LeadersSection(leaders: [
                (L10n.seasonEraMetricLabel, leaders.era),
                (L10n.statsStrikeoutsLabel, leaders.strikeouts),
                (L10n.statsInningsLabel, leaders.innings),
            ])
            StatsTableSection(
                columns: [
                    .init(label: L10n.seasonEraMetricLabel, width: 54),
                    .init(label: L10n.statsInningsLabel, width: 44),
                    .init(label: L10n.statsStrikeoutsLabel, width: 40),
                    .init(label: L10n.statsWhipLabel, width: 50),
                    .init(label: L10n.statsAppearancesLabel, width: 36),
                ],
                rows: rows.map { row in
                    .init(playerName: row.playerName, values: [
                        row.stats.eraLabel, row.stats.inningsLabel, "\(row.stats.strikeouts)",
                        row.stats.whipLabel, "\(row.stats.games)",
                    ])
                }
            )
        }
    }

    private func emptySection(_ label: LocalizedStringResource) -> some View {
        Section {
            Text(label)
                .foregroundStyle(.secondary)
        }
    }
}

private enum StatsCategory: Hashable {
    case batting, pitching
}

private struct StatsFilterMenu: View {
    @Binding var period: StatsPeriod
    @Binding var playerFilter: String?
    let months: [DateComponents]
    let playerNames: [String]

    private var isActive: Bool { !period.isAll || playerFilter != nil }

    var body: some View {
        Menu {
            Picker(L10n.statsPeriodSectionLabel, selection: $period) {
                Text(L10n.statsPeriodAll).tag(StatsPeriod.all)
                ForEach(months, id: \.self) { components in
                    if let year = components.year, let month = components.month {
                        Text(L10n.statsPeriodMonth(year, month))
                            .tag(StatsPeriod.month(year: year, month: month))
                    }
                }
            }
            .pickerStyle(.inline)

            if playerNames.count > 1 {
                Picker(L10n.playerSectionTitle, selection: $playerFilter) {
                    Text(L10n.statsFilterAllPlayers).tag(String?.none)
                    ForEach(playerNames, id: \.self) { name in
                        Text(name).tag(String?.some(name))
                    }
                }
                .pickerStyle(.inline)
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .symbolVariant(isActive ? .circle.fill : .none)
        }
        .accessibilityLabel(L10n.statsFilterLabel)
        .accessibilityIdentifier("statsFilter")
    }
}

/// 部門ごとの1位を大きく出す。
private struct LeadersSection: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let leaders: [(label: LocalizedStringResource, leader: StatLeader?)]

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.md))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.xs))

        Section {
            layout {
                ForEach(leaders.indices, id: \.self) { index in
                    let entry = leaders[index]
                    VStack(spacing: 0) {
                        Text(entry.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(verbatim: entry.leader?.value ?? "–")
                            .scoreFont(54, relativeTo: .largeTitle)
                            .foregroundStyle(entry.leader == nil ? Color.secondary : Color.accentColor)
                        Text(verbatim: entry.leader?.playerName ?? " ")
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, Spacing.xxs)
        }
    }
}

/// 1人1行の成績表。先頭の列だけ大きくして、並べて比べる数字を示す。
private struct StatsTableSection: View {
    struct Column {
        let label: LocalizedStringResource
        let width: CGFloat
    }

    struct Row: Identifiable {
        let playerName: String
        let values: [String]

        var id: String { playerName }
    }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title2) private var widthScale: CGFloat = 1

    let columns: [Column]
    let rows: [Row]

    /// 列を広げすぎると名前の欄が無くなるため、伸ばすのはここまで。あとは数字を縮めて収める。
    private static let maxWidthScale: CGFloat = 1.12
    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        Section {
            if !isStacked {
                line(name: String(localized: L10n.playerSectionTitle), values: columns.map { String(localized: $0.label) }, isHeader: true)
                    .accessibilityHidden(true)
            }
            ForEach(rows) { row in
                Group {
                    if isStacked {
                        stackedRow(row)
                    } else {
                        line(name: row.playerName, values: row.values, isHeader: false)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: spokenRow(row)))
            }
        }
    }

    private func spokenRow(_ row: Row) -> String {
        let stats = zip(columns, row.values).map { "\(String(localized: $0.label)) \($1)" }
        return ([row.playerName] + stats).joined(separator: ", ")
    }

    private func line(name: String, values: [String], isHeader: Bool) -> some View {
        HStack(spacing: 0) {
            Text(name)
                .font(isHeader ? .caption : .body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(values.indices, id: \.self) { index in
                Group {
                    if isHeader {
                        Text(values[index]).font(.caption)
                    } else if index == 0 {
                        Text(values[index]).scoreFont(24)
                    } else {
                        Text(values[index]).scoreFont(18, weight: .medium)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: columns[index].width * min(widthScale, Self.maxWidthScale), alignment: .trailing)
            }
        }
        .foregroundStyle(isHeader ? .secondary : .primary)
    }

    private func stackedRow(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(row.playerName)
                .font(.headline)
            ForEach(columns.indices, id: \.self) { index in
                HStack {
                    Text(columns[index].label)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: Spacing.sm)
                    Text(row.values[index])
                        .scoreFont(20, weight: index == 0 ? .heavy : .medium)
                }
            }
        }
    }
}
