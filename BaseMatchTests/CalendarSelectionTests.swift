import Foundation
import Testing

@testable import BaseMatch

@Suite("カレンダーの月移動で選ぶ日")
struct CalendarSelectionTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test("今月なら、試合の有無に関わらず今日を選ぶ")
    func currentMonthSelectsToday() {
        let selected = CalendarSelection.initialDate(
            inMonthStartingAt: day(2026, 12, 1),
            today: day(2026, 12, 19),
            gameDays: [day(2026, 12, 3)],
            calendar: calendar
        )
        #expect(selected == day(2026, 12, 19))
    }

    @Test("ほかの月なら、その月で最初に試合がある日を選ぶ")
    func otherMonthSelectsFirstGameDay() {
        let selected = CalendarSelection.initialDate(
            inMonthStartingAt: day(2026, 11, 1),
            today: day(2026, 12, 19),
            gameDays: [day(2026, 11, 11), day(2026, 10, 30), day(2026, 11, 4), day(2026, 12, 3)],
            calendar: calendar
        )
        #expect(selected == day(2026, 11, 4))
    }

    @Test("試合が無い月は 1 日を選ぶ")
    func monthWithoutGamesSelectsFirstDay() {
        let selected = CalendarSelection.initialDate(
            inMonthStartingAt: day(2026, 9, 1),
            today: day(2026, 12, 19),
            gameDays: [day(2026, 11, 4)],
            calendar: calendar
        )
        #expect(selected == day(2026, 9, 1))
    }
}
