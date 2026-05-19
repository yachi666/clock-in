import Foundation
import SwiftData

#if DEBUG
@MainActor
enum PresenceDemoDataSeeder {
    private static let launchArgument = "--presence-demo-data"

    static func seedIfRequested(store: AttendanceStore, context: ModelContext) throws {
        guard CommandLine.arguments.contains(launchArgument) else { return }

        let calendar = Calendar.gregorianCN
        let now = Date()
        let currentYear = calendar.component(.year, from: now)

        try store.saveWorkplace(
            latitude: 31.2304,
            longitude: 121.4737,
            radiusMeters: 200,
            now: now
        )

        try seedAttendanceDays(store: store, calendar: calendar, now: now)
        try seedHolidayCalendar(context: context, year: currentYear)
    }

    private static func seedAttendanceDays(
        store: AttendanceStore,
        calendar: Calendar,
        now: Date
    ) throws {
        let monthStart = calendar.dateInterval(of: .month, for: now)?.start ?? now
        let currentDay = calendar.component(.day, from: now)
        var insertedWorkdays = 0

        for offset in 0..<currentDay {
            guard let date = calendar.date(byAdding: .day, value: offset, to: monthStart) else { continue }
            let weekday = calendar.component(.weekday, from: date)
            guard weekday != 1, weekday != 7 else { continue }
            guard !isDemoPublicHoliday(date, calendar: calendar) else { continue }

            insertedWorkdays += 1
            let isToday = calendar.isDate(date, inSameDayAs: now)
            let arrivedAt = calendar.date(bySettingHour: 8 + insertedWorkdays % 2, minute: 48 + insertedWorkdays % 9, second: 0, of: date)
            let leftAt = isToday ? nil : calendar.date(bySettingHour: 18, minute: 10 + insertedWorkdays % 35, second: 0, of: date)

            let totalDuration: TimeInterval
            let status: AttendanceStatus
            if let arrivedAt, let leftAt {
                totalDuration = leftAt.timeIntervalSince(arrivedAt)
                status = .present
            } else {
                totalDuration = 0
                status = .pending
            }

            try store.upsertAttendanceDay(
                AttendanceDay(
                    dayIdentifier: dayIdentifier(for: date, calendar: calendar),
                    arrivedAt: arrivedAt,
                    leftAt: leftAt,
                    totalDuration: totalDuration,
                    status: status
                )
            )
        }
    }

    private static func seedHolidayCalendar(context: ModelContext, year: Int) throws {
        let calendar = HolidayCalendar(
            year: year,
            region: "CN",
            entries: [
                HolidayEntry(date: "\(year)-01-01", name: "New Year's Day", type: .publicHoliday),
                HolidayEntry(date: "\(year)-05-01", name: "Labor Day", type: .publicHoliday),
                HolidayEntry(date: "\(year)-05-02", name: "Labor Day", type: .publicHoliday),
                HolidayEntry(date: "\(year)-05-03", name: "Labor Day", type: .publicHoliday),
                HolidayEntry(date: "\(year)-05-04", name: "Labor Day", type: .publicHoliday),
                HolidayEntry(date: "\(year)-05-05", name: "Labor Day", type: .publicHoliday)
            ]
        )
        try HolidayService().cache(calendar, in: context)
    }

    private static func dayIdentifier(for date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(
            format: "%04d-%02d-%02d",
            components.year ?? 0,
            components.month ?? 0,
            components.day ?? 0
        )
    }

    private static func isDemoPublicHoliday(_ date: Date, calendar: Calendar) -> Bool {
        let components = calendar.dateComponents([.month, .day], from: date)
        return components.month == 5 && (1...5).contains(components.day ?? 0)
    }
}
#endif
