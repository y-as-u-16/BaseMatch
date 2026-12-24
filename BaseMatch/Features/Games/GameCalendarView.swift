import SwiftUI
import UIKit

/// 標準のカレンダー。試合のある日に勝敗の文字を出す。
/// 年月の見出しを押すと、離れた月へ飛ぶホイールが標準で開く。
struct GameCalendarView: UIViewRepresentable {
    @Environment(\.locale) private var locale

    @Binding var selectedDate: Date
    let resultsByDate: [Date: [GameRecordResult]]

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UICalendarView {
        let view = UICalendarView()
        view.calendar = .current
        view.locale = locale
        view.tintColor = UIColor(Color.accentBehindWhiteText)
        view.accessibilityIdentifier = "gameCalendar"
        view.delegate = context.coordinator
        view.selectionBehavior = UICalendarSelectionSingleDate(delegate: context.coordinator)
        // 既定のままだと画面幅より広がり、List の行からはみ出す。
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        context.coordinator.select(selectedDate, in: view, animated: false)
        return view
    }

    func updateUIView(_ view: UICalendarView, context: Context) {
        let previous = context.coordinator.parent
        context.coordinator.parent = self

        if view.locale != locale {
            view.locale = locale
            // 言語を変えると選択日の塗りが消えるため、選び直させる。
            (view.selectionBehavior as? UICalendarSelectionSingleDate)?.setSelected(nil, animated: false)
        }

        if previous.locale != locale {
            let days = Set(resultsByDate.keys)
            view.reloadDecorations(forDateComponents: days.map { Self.components($0) }, animated: false)
        } else if previous.resultsByDate != resultsByDate {
            let days = Set(previous.resultsByDate.keys).union(resultsByDate.keys)
                .filter { previous.resultsByDate[$0] != resultsByDate[$0] }
            view.reloadDecorations(forDateComponents: days.map { Self.components($0) }, animated: false)
        }

        context.coordinator.select(selectedDate, in: view, animated: true)
    }

    /// 和暦では年だけだと元号が決まらず、2019年4月以前が令和として扱われるため era も渡す。
    static func components(_ date: Date, calendar: Calendar = .current) -> DateComponents {
        calendar.dateComponents([.calendar, .era, .year, .month, .day], from: date)
    }

    @MainActor
    final class Coordinator: NSObject, UICalendarViewDelegate, UICalendarSelectionSingleDateDelegate {
        fileprivate var parent: GameCalendarView

        fileprivate init(parent: GameCalendarView) {
            self.parent = parent
        }

        /// 画面の側で日付が変わったときだけ、カレンダーの選択と表示月を合わせる。
        fileprivate func select(_ date: Date, in view: UICalendarView, animated: Bool) {
            guard let selection = view.selectionBehavior as? UICalendarSelectionSingleDate else { return }
            let current = selection.selectedDate.flatMap(Calendar.current.date(from:))
            guard current != date else { return }

            let target = GameCalendarView.components(date)
            selection.setSelected(target, animated: animated)
            let visibleMonth = Calendar.current.date(from: Calendar.current.visibleMonth(of: view))
            if !Calendar.current.isDate(date, equalTo: visibleMonth ?? .distantPast, toGranularity: .month) {
                view.setVisibleDateComponents(target, animated: animated)
            }
        }

        func calendarView(
            _ calendarView: UICalendarView, decorationFor dateComponents: DateComponents
        ) -> UICalendarView.Decoration? {
            guard let date = Calendar.current.date(from: dateComponents),
                  let results = parent.resultsByDate[date.dateKey]
            else { return nil }
            return .customView { GameResultMarks(results: results).makeLabel() }
        }

        func calendarView(
            _ calendarView: UICalendarView,
            didChangeVisibleDateComponentsFrom previousDateComponents: DateComponents
        ) {
            let calendar = Calendar.current
            guard let month = calendar.date(from: calendar.visibleMonth(of: calendarView)),
                  !calendar.isDate(parent.selectedDate, equalTo: month, toGranularity: .month)
            else { return }

            parent.selectedDate = CalendarSelection.initialDate(
                inMonthStartingAt: month,
                today: Date(),
                gameDays: parent.resultsByDate.keys
            )
        }

        func dateSelection(
            _ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?
        ) {
            guard let date = dateComponents.flatMap(Calendar.current.date(from:)) else { return }
            parent.selectedDate = date.dateKey
        }

        /// 選択中の日をもう一度押しても選択を外さない。下の一覧が何の日か分からなくなるため。
        func dateSelection(
            _ selection: UICalendarSelectionSingleDate, canSelectDate dateComponents: DateComponents?
        ) -> Bool {
            dateComponents != nil
        }
    }
}

private extension Calendar {
    func visibleMonth(of view: UICalendarView) -> DateComponents {
        DateComponents(
            era: view.visibleDateComponents.era,
            year: view.visibleDateComponents.year,
            month: view.visibleDateComponents.month,
            day: 1
        )
    }
}

/// カレンダーの日付の下に出す勝敗の文字。1日に何試合もあると幅が足りないため3つまで。
private struct GameResultMarks {
    let results: [GameRecordResult]

    private static let limit = 3

    @MainActor
    func makeLabel() -> UILabel {
        let text = NSMutableAttributedString()
        for result in results.prefix(Self.limit) {
            text.append(NSAttributedString(
                string: String(localized: result.shortLabel),
                attributes: [
                    .font: UIFont.systemFont(ofSize: 12, weight: .heavy),
                    .foregroundColor: result == .win ? UIColor(Color.accentColor) : .secondaryLabel,
                ]
            ))
        }
        let label = UILabel()
        label.attributedText = text
        label.accessibilityLabel = results.map { String(localized: $0.label) }.joined(separator: ", ")
        return label
    }
}
