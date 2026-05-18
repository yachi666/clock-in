import SwiftData
import SwiftUI
import UIKit

/// Loads dashboard data and renders DashboardView with live store/holiday data.
@MainActor
struct DashboardLoader: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var appState

    @State private var loadResult: DashboardLoadResult?
    @State private var selectedMonthIdentifier = DashboardMonthNavigator.currentMonth()
    @State private var selectedPage: DashboardPage = .home

    private let holidayService = HolidayService()

    var body: some View {
        Group {
            if let result = loadResult {
                switch result {
                case .loaded(let summary, let days, let holidayCalendar):
                    dashboardPager(summary: summary, attendanceDays: days, holidayCalendar: holidayCalendar)
                case .holidayUnavailable(let presentDays, let days, let monthIdentifier):
                    dashboardPager(
                        summary: .unavailable(monthIdentifier: monthIdentifier, presentDays: presentDays),
                        attendanceDays: days,
                        workingDaysUnavailable: true
                    )
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: selectedMonthIdentifier) { await reload(monthIdentifier: selectedMonthIdentifier) }
    }

    private func reload(monthIdentifier: String) async {
        let coordinator = DashboardLoadCoordinator(
            store: AttendanceStore(context: modelContext),
            holidayService: holidayService,
            context: modelContext
        )
        let result = await coordinator.load(monthIdentifier: monthIdentifier)
        guard !Task.isCancelled else { return }
        loadResult = result
    }

    private func dashboardPager(
        summary: MonthlySummary,
        attendanceDays: [AttendanceDay],
        holidayCalendar: HolidayCalendar? = nil,
        workingDaysUnavailable: Bool = false
    ) -> some View {
        DashboardPager(
            selectedPage: $selectedPage,
            records: {
                DashboardRecordsView(
                    summary: summary,
                    attendanceDays: attendanceDays,
                    holidayCalendar: holidayCalendar,
                    workingDaysUnavailable: workingDaysUnavailable
                )
            },
            home: {
                DashboardView(
                    summary: summary,
                    attendanceDays: attendanceDays,
                    holidayCalendar: holidayCalendar,
                    workingDaysUnavailable: workingDaysUnavailable,
                    onPreviousMonth: {
                        withAnimation(.easeOut(duration: 0.2)) {
                            selectedMonthIdentifier = DashboardMonthNavigator.previousMonth(from: selectedMonthIdentifier)
                        }
                    },
                    onNextMonth: {
                        withAnimation(.easeOut(duration: 0.2)) {
                            selectedMonthIdentifier = DashboardMonthNavigator.nextMonth(from: selectedMonthIdentifier)
                        }
                    },
                    onCurrentMonth: {
                        let currentMonth = DashboardMonthNavigator.currentMonth()
                        guard selectedMonthIdentifier != currentMonth else { return }
                        withAnimation(.easeOut(duration: 0.2)) {
                            selectedMonthIdentifier = currentMonth
                        }
                    }
                )
            },
            settings: {
                SetupView(
                    appState: appState,
                    store: AttendanceStore(context: modelContext)
                )
            }
        )
    }
}

private struct DashboardPager<Records: View, Home: View, Settings: View>: View {
    @Binding var selectedPage: DashboardPage
    @ViewBuilder var records: () -> Records
    @ViewBuilder var home: () -> Home
    @ViewBuilder var settings: () -> Settings

    @State private var dragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                records()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                home()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                settings()
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .offset(x: -CGFloat(selectedPage.rawValue) * proxy.size.width + dragOffset)
            .animation(.spring(response: 0.34, dampingFraction: 0.88), value: selectedPage)
            .animation(.interactiveSpring(response: 0.28, dampingFraction: 0.9), value: dragOffset)
            .contentShape(Rectangle())
            .simultaneousGesture(pageGesture(width: proxy.size.width))
        }
        .background(Color.dashboardCanvas)
        .ignoresSafeArea()
    }

    private func pageGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 36, coordinateSpace: .local)
            .onChanged { value in
                guard DashboardPageSwipeResolver.isHorizontal(value.translation) else { return }
                dragOffset = rubberBandedOffset(value.translation.width, width: width)
            }
            .onEnded { value in
                defer { dragOffset = 0 }
                guard let nextPage = DashboardPageSwipeResolver.resolvedPage(
                    from: selectedPage,
                    translation: value.translation,
                    width: width
                ) else { return }

                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                selectedPage = nextPage
            }
    }

    private func rubberBandedOffset(_ offset: CGFloat, width: CGFloat) -> CGFloat {
        let movingPastFirst = selectedPage == .records && offset > 0
        let movingPastLast = selectedPage == .settings && offset < 0
        return movingPastFirst || movingPastLast ? 0 : offset
    }
}

private struct AppearanceModeControl: View {
    @AppStorage(PresenceAppearanceMode.storageKey) private var appearanceModeRaw = PresenceAppearanceMode.system.rawValue

    private var selectedMode: PresenceAppearanceMode {
        PresenceAppearanceMode(rawValue: appearanceModeRaw) ?? .system
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(PresenceAppearanceMode.allCases) { mode in
                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        appearanceModeRaw = mode.rawValue
                    }
                } label: {
                    Label(mode.label, systemImage: mode.systemImage)
                        .labelStyle(.iconOnly)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(selectedMode == mode ? Color.recordsSelectedInk : Color.recordsMuted)
                        .frame(width: 34, height: 30)
                        .background(selectedMode == mode ? Color.recordsSelectedFill : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mode.label)
            }
        }
        .padding(4)
        .background(Color.recordsPanel.opacity(0.82), in: Capsule())
        .overlay {
            Capsule()
                .stroke(Color.recordsLine, lineWidth: 1)
        }
    }
}

private struct DashboardRecordsView: View {
    let summary: MonthlySummary
    let attendanceDays: [AttendanceDay]
    let holidayCalendar: HolidayCalendar?
    let workingDaysUnavailable: Bool
    @State private var recordListContentHeight: CGFloat = 0
    @State private var recordListViewportHeight: CGFloat = 0

    private var monthParts: (month: String, year: String) {
        DashboardMonthTitleParts.parts(from: summary.monthIdentifier)
    }

    private var sortedRecords: [AttendanceDay] {
        attendanceDays.sorted { $0.dayIdentifier > $1.dayIdentifier }
    }

    private var canScrollRecordList: Bool {
        recordListContentHeight > recordListViewportHeight + 1
    }

    var body: some View {
        ZStack {
            recordBackground
            VStack(alignment: .leading, spacing: 26) {
                header
                summaryStrip
                recordListScrollArea
            }
            .padding(.horizontal, 24)
            .padding(.top, 64)
            .padding(.bottom, 28)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Monthly records")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.recordsMuted)
                        .textCase(.uppercase)
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(monthParts.month)
                            .font(.system(size: 34, weight: .semibold, design: .serif))
                            .foregroundStyle(Color.recordsInk)
                        Text(monthParts.year)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Color.recordsMuted)
                    }
                }

                Spacer(minLength: 16)
                AppearanceModeControl()
            }
        }
    }

    private var summaryStrip: some View {
        HStack(spacing: 12) {
            recordMetric(value: "\(summary.presentDays)", label: "Present")
            recordMetric(value: workingDaysUnavailable ? "--" : "\(summary.workingDays)", label: "Workdays")
            recordMetric(value: "\(sortedRecords.count)", label: "Records")
        }
    }

    private func recordMetric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.recordsInk)
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.recordsMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.recordsPanel.opacity(0.74), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.recordsLine, lineWidth: 1)
        }
    }

    @ViewBuilder
    private var recordList: some View {
        if sortedRecords.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("No check-ins yet")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.recordsInk)
                Text("When this month has arrival or leave data, it will appear here.")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Color.recordsMuted)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.recordsPanel.opacity(0.74), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.recordsLine, lineWidth: 1)
            }
        } else {
            LazyVStack(spacing: 10) {
                ForEach(sortedRecords, id: \.dayIdentifier) { record in
                    DashboardRecordRow(record: record, holiday: holiday(for: record.dayIdentifier))
                }
            }
        }
    }

    private var recordListScrollArea: some View {
        ScrollView {
            recordList
                .padding(.bottom, 8)
                .background {
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: DashboardRecordListContentHeightPreferenceKey.self,
                            value: proxy.size.height
                        )
                    }
                }
        }
        .scrollDisabled(!canScrollRecordList)
        .scrollIndicators(canScrollRecordList ? .visible : .hidden)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: DashboardRecordListViewportHeightPreferenceKey.self,
                    value: proxy.size.height
                )
            }
        }
        .onPreferenceChange(DashboardRecordListContentHeightPreferenceKey.self) {
            recordListContentHeight = $0
        }
        .onPreferenceChange(DashboardRecordListViewportHeightPreferenceKey.self) {
            recordListViewportHeight = $0
        }
    }

    private var recordBackground: some View {
        LinearGradient(
            colors: [Color.recordsBackgroundTop, Color.recordsBackgroundBottom],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private func holiday(for identifier: String) -> HolidayEntry? {
        holidayCalendar?.entries.first { $0.date == identifier }
    }
}

private struct DashboardRecordListContentHeightPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct DashboardRecordListViewportHeightPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct DashboardRecordRow: View {
    let record: AttendanceDay
    let holiday: HolidayEntry?

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MMM d"
        return formatter
    }()

    private static let weekdayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }()

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(displayDate)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Color.recordsInk)
                Text(weekday)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.recordsMuted)
            }
            .frame(width: 72, alignment: .leading)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    statusPill
                    if let holiday {
                        Text(holiday.name)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.recordsMuted)
                            .lineLimit(1)
                    }
                }
                HStack(spacing: 12) {
                    timeChip(title: "In", value: formatted(record.arrivedAt))
                    timeChip(title: "Out", value: formatted(record.leftAt))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.recordsPanel.opacity(0.78), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.recordsLine, lineWidth: 1)
        }
    }

    private var statusPill: some View {
        Text(statusText)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(statusColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(statusColor.opacity(0.12), in: Capsule())
    }

    private func timeChip(title: String, value: String) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .foregroundStyle(Color.recordsMuted)
            Text(value)
                .foregroundStyle(Color.recordsInk)
        }
        .font(.system(size: 13, weight: .medium, design: .monospaced))
    }

    private var displayDate: String {
        date.map(Self.dayFormatter.string(from:)) ?? record.dayIdentifier
    }

    private var weekday: String {
        date.map(Self.weekdayFormatter.string(from:)) ?? ""
    }

    private var date: Date? {
        DateFormatter.dashboardRecordIdentifierFormatter.date(from: record.dayIdentifier)
    }

    private var statusText: String {
        switch record.status {
        case .present:
            return "Present"
        case .pending:
            return "Pending"
        case .absent:
            return "Absent"
        }
    }

    private var statusColor: Color {
        switch record.status {
        case .present:
            return Color.recordsAccent
        case .pending:
            return Color.recordsWarning
        case .absent:
            return Color.recordsMuted
        }
    }

    private func formatted(_ date: Date?) -> String {
        guard let date else { return "--:--" }
        return Self.timeFormatter.string(from: date)
    }
}

private extension DateFormatter {
    static let dashboardRecordIdentifierFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}

private extension Color {
    static let recordsBackgroundTop = Color(light: Color(red: 250 / 255, green: 247 / 255, blue: 241 / 255), dark: Color(red: 22 / 255, green: 25 / 255, blue: 24 / 255))
    static let recordsBackgroundBottom = Color(light: Color(red: 238 / 255, green: 246 / 255, blue: 244 / 255), dark: Color(red: 12 / 255, green: 17 / 255, blue: 16 / 255))
    static let recordsPanel = Color(light: .white, dark: Color(red: 31 / 255, green: 36 / 255, blue: 34 / 255))
    static let recordsInk = Color(light: Color(red: 31 / 255, green: 36 / 255, blue: 32 / 255), dark: Color(red: 239 / 255, green: 243 / 255, blue: 238 / 255))
    static let recordsMuted = Color(light: Color(red: 100 / 255, green: 111 / 255, blue: 103 / 255), dark: Color(red: 156 / 255, green: 166 / 255, blue: 158 / 255))
    static let recordsLine = Color(light: Color(red: 217 / 255, green: 224 / 255, blue: 215 / 255), dark: Color(red: 55 / 255, green: 65 / 255, blue: 61 / 255))
    static let recordsAccent = Color(light: Color(red: 23 / 255, green: 127 / 255, blue: 96 / 255), dark: Color(red: 79 / 255, green: 205 / 255, blue: 161 / 255))
    static let recordsWarning = Color(light: Color(red: 176 / 255, green: 119 / 255, blue: 35 / 255), dark: Color(red: 236 / 255, green: 179 / 255, blue: 87 / 255))
    static let recordsSelectedFill = Color(light: Color(red: 31 / 255, green: 36 / 255, blue: 32 / 255), dark: Color(red: 239 / 255, green: 243 / 255, blue: 238 / 255))
    static let recordsSelectedInk = Color(light: .white, dark: Color(red: 20 / 255, green: 24 / 255, blue: 22 / 255))
    static let dashboardCanvas = Color(light: .white, dark: Color(red: 11 / 255, green: 13 / 255, blue: 16 / 255))
}

private extension Color {
    init(light: Color, dark: Color) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}
