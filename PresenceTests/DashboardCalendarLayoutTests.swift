import XCTest
@testable import Presence

final class DashboardCalendarLayoutTests: XCTestCase {
    func testAdjacentMonthIdentifiers() {
        XCTAssertEqual(DashboardMonthNavigator.previousMonth(from: "2026-04"), "2026-03")
        XCTAssertEqual(DashboardMonthNavigator.nextMonth(from: "2026-04"), "2026-05")
        XCTAssertEqual(DashboardMonthNavigator.previousMonth(from: "2026-01"), "2025-12")
        XCTAssertEqual(DashboardMonthNavigator.nextMonth(from: "2026-12"), "2027-01")
    }

    func testCurrentMonthIdentifierUsesProvidedCalendarAndDate() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 5, day: 6, hour: 11)))

        XCTAssertEqual(DashboardMonthNavigator.currentMonth(calendar: calendar, now: now), "2026-05")
    }

    func testPageSwipeResolverMovesRightFromHomeToRecords() {
        XCTAssertEqual(
            DashboardPageSwipeResolver.resolvedPage(
                from: .home,
                translation: CGSize(width: 90, height: 8),
                width: 390
            ),
            .records
        )
    }

    func testPageSwipeResolverMovesLeftFromHomeToSettings() {
        XCTAssertEqual(
            DashboardPageSwipeResolver.resolvedPage(
                from: .home,
                translation: CGSize(width: -90, height: 8),
                width: 390
            ),
            .settings
        )
    }

    func testPageSwipeResolverIgnoresShortAndVerticalDrags() {
        XCTAssertNil(DashboardPageSwipeResolver.resolvedPage(
            from: .home,
            translation: CGSize(width: 40, height: 0),
            width: 390
        ))
        XCTAssertNil(DashboardPageSwipeResolver.resolvedPage(
            from: .home,
            translation: CGSize(width: 90, height: 120),
            width: 390
        ))
    }

    func testPageSwipeResolverClampsAtEdges() {
        XCTAssertNil(DashboardPageSwipeResolver.resolvedPage(
            from: .records,
            translation: CGSize(width: 100, height: 0),
            width: 390
        ))
        XCTAssertNil(DashboardPageSwipeResolver.resolvedPage(
            from: .settings,
            translation: CGSize(width: -100, height: 0),
            width: 390
        ))
    }

    func testMonthTitlePartsRejectInvalidMonthInsteadOfCrashing() {
        XCTAssertEqual(
            DashboardMonthTitleParts.parts(from: "2026-13").month,
            "2026-13"
        )
    }

    func testBuildMarksTodayInCurrentMonth() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

        let today = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 4, day: 16)))
        let days = DashboardCalendarLayout.build(
            monthIdentifier: "2026-04",
            attendanceDays: [],
            calendar: calendar,
            today: today
        )

        XCTAssertEqual(days.filter(\.isToday).map(\.identifier), ["2026-04-16"])
    }

    func testBuildMarksHolidayEntriesForCalendarDays() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

        let today = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 5, day: 1)))
        let holidayCalendar = HolidayCalendar(year: 2026, region: "CN", entries: [
            HolidayEntry(date: "2026-05-01", name: "劳动节", type: .publicHoliday),
            HolidayEntry(date: "2026-05-09", name: "补班", type: .transferWorkday)
        ])

        let days = DashboardCalendarLayout.build(
            monthIdentifier: "2026-05",
            attendanceDays: [],
            holidayCalendar: holidayCalendar,
            calendar: calendar,
            today: today
        )

        let holiday = try XCTUnwrap(days.first { $0.identifier == "2026-05-01" }?.holiday)
        XCTAssertEqual(holiday.name, "劳动节")
        XCTAssertEqual(holiday.type, .publicHoliday)

        let workday = try XCTUnwrap(days.first { $0.identifier == "2026-05-09" }?.holiday)
        XCTAssertEqual(workday.name, "补班")
        XCTAssertEqual(workday.type, .transferWorkday)
    }

    func testSetupMapFocusSitsInVisibleMapAreaAboveBottomCard() {
        XCTAssertEqual(
            SetupMapFocusLayout.markerY(in: CGSize(width: 390, height: 800)),
            240
        )
    }

    func testSetupMapFocusStaysInsideSmallVisibleMapArea() {
        let markerY = SetupMapFocusLayout.markerY(in: CGSize(width: 390, height: 400))

        XCTAssertLessThanOrEqual(markerY, 80)
        XCTAssertGreaterThanOrEqual(markerY, 0)
    }

    func testBuildsFigmaStyleCalendarStatesFromRealAttendance() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!

        let today = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 4, day: 16)))
        let days = DashboardCalendarLayout.build(
            monthIdentifier: "2026-04",
            attendanceDays: [
                AttendanceDay(dayIdentifier: "2026-04-15", arrivedAt: try date(calendar, 2026, 4, 15, 9, 5), leftAt: try date(calendar, 2026, 4, 15, 18, 30), totalDuration: 33_900, status: .present),
                AttendanceDay(dayIdentifier: "2026-04-16", arrivedAt: try date(calendar, 2026, 4, 16, 9, 10), leftAt: nil, totalDuration: 0, status: .pending)
            ],
            calendar: calendar,
            today: today
        )

        XCTAssertEqual(days.count, 35)
        XCTAssertEqual(days.prefix(3).map(\.status), [.empty, .empty, .empty])

        let presentDay = try XCTUnwrap(days.first { $0.identifier == "2026-04-15" })
        XCTAssertEqual(presentDay.status, .present)
        XCTAssertEqual(presentDay.attendance?.leftAt, try date(calendar, 2026, 4, 15, 18, 30))

        let incompleteDay = try XCTUnwrap(days.first { $0.identifier == "2026-04-16" })
        XCTAssertEqual(incompleteDay.status, .incomplete)
        XCTAssertEqual(incompleteDay.attendance?.arrivedAt, try date(calendar, 2026, 4, 16, 9, 10))

        let futureDay = try XCTUnwrap(days.first { $0.identifier == "2026-04-17" })
        XCTAssertEqual(futureDay.status, .future)
    }

    func testDayVisualSemanticsMapsStatusToQuietHaloMarkers() {
        let presentDay = DashboardCalendarDay(
            id: "2026-05-01",
            date: 1,
            identifier: "2026-05-01",
            status: .present,
            isCurrentMonth: true,
            attendance: AttendanceDay(
                dayIdentifier: "2026-05-01",
                arrivedAt: Date(timeIntervalSince1970: 1_777_555_200),
                leftAt: Date(timeIntervalSince1970: 1_777_589_400),
                totalDuration: 34_200,
                status: .present
            )
        )
        let incompleteDay = DashboardCalendarDay(
            id: "2026-05-02",
            date: 2,
            identifier: "2026-05-02",
            status: .incomplete,
            isCurrentMonth: true,
            attendance: AttendanceDay(
                dayIdentifier: "2026-05-02",
                arrivedAt: Date(timeIntervalSince1970: 1_777_641_600),
                leftAt: nil,
                totalDuration: 0,
                status: .pending
            )
        )
        let futureDay = DashboardCalendarDay(
            id: "2026-05-03",
            date: 3,
            identifier: "2026-05-03",
            status: .future,
            isCurrentMonth: true,
            attendance: nil
        )
        let emptyDay = DashboardCalendarDay(
            id: "2026-05-04",
            date: 4,
            identifier: "2026-05-04",
            status: .empty,
            isCurrentMonth: true,
            attendance: nil
        )

        XCTAssertEqual(DashboardDayVisualSemantics.marker(for: presentDay), .presentSignal)
        XCTAssertEqual(DashboardDayVisualSemantics.marker(for: incompleteDay), .incompleteRing)
        XCTAssertEqual(DashboardDayVisualSemantics.marker(for: futureDay), .futureDot)
        XCTAssertEqual(DashboardDayVisualSemantics.marker(for: emptyDay), .none)

        XCTAssertTrue(DashboardDayVisualSemantics.emphasizesDate(for: presentDay))
        XCTAssertTrue(DashboardDayVisualSemantics.emphasizesDate(for: incompleteDay))
        XCTAssertFalse(DashboardDayVisualSemantics.emphasizesDate(for: futureDay))
        XCTAssertFalse(DashboardDayVisualSemantics.emphasizesDate(for: emptyDay))
    }

    func testDayVisualSemanticsReturnsHolidayBadgeTextAndTone() {
        let holidayDay = DashboardCalendarDay(
            id: "2026-05-01",
            date: 1,
            identifier: "2026-05-01",
            status: .empty,
            isCurrentMonth: true,
            holiday: HolidayEntry(date: "2026-05-01", name: "劳动节", type: .publicHoliday),
            attendance: nil
        )
        let transferWorkday = DashboardCalendarDay(
            id: "2026-05-10",
            date: 10,
            identifier: "2026-05-10",
            status: .empty,
            isCurrentMonth: true,
            holiday: HolidayEntry(date: "2026-05-10", name: "补班", type: .transferWorkday),
            attendance: nil
        )
        let ordinaryDay = DashboardCalendarDay(
            id: "2026-05-12",
            date: 12,
            identifier: "2026-05-12",
            status: .empty,
            isCurrentMonth: true,
            attendance: nil
        )

        XCTAssertEqual(DashboardDayVisualSemantics.badge(for: holidayDay), .label(text: "休", tone: .holiday))
        XCTAssertEqual(DashboardDayVisualSemantics.badge(for: transferWorkday), .label(text: "班", tone: .transferWorkday))
        XCTAssertEqual(DashboardDayVisualSemantics.badge(for: ordinaryDay), .none)
    }

    private func date(_ calendar: Calendar, _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)))
    }
}
