import Foundation

enum CalendarSelection {
    /// 月を移したときに選ぶ日。1 日を選ぶと「試合なし」ばかり出て、試合を探しに来た人が迷う（#60）。
    /// 今月なら今日、ほかの月は最初に試合がある日、試合が無ければ月の初日。
    static func initialDate(
        inMonthStartingAt month: Date,
        today: Date,
        gameDays: some Sequence<Date>,
        calendar: Calendar = .current
    ) -> Date {
        if calendar.isDate(today, equalTo: month, toGranularity: .month) {
            return calendar.startOfDay(for: today)
        }
        let firstGameDay = gameDays
            .filter { calendar.isDate($0, equalTo: month, toGranularity: .month) }
            .min()
        return firstGameDay.map { calendar.startOfDay(for: $0) } ?? month
    }
}
