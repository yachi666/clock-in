import SwiftUI
import UIKit

struct DashboardView: View {
    let summary: MonthlySummary
    let attendanceDays: [AttendanceDay]
    var holidayCalendar: HolidayCalendar?
    var workingDaysUnavailable: Bool = false
    var onPreviousMonth: (() -> Void)?
    var onNextMonth: (() -> Void)?
    var onCurrentMonth: (() -> Void)?

    private var calendarDays: [DashboardCalendarDay] {
        DashboardCalendarLayout.build(
            monthIdentifier: summary.monthIdentifier,
            attendanceDays: attendanceDays,
            holidayCalendar: holidayCalendar
        )
    }

    private var progress: Double {
        guard !workingDaysUnavailable, summary.workingDays > 0 else { return 0 }
        return min(1, Double(summary.presentDays) / Double(summary.workingDays))
    }

    private var monthParts: (month: String, year: String) {
        DashboardMonthTitleParts.parts(from: summary.monthIdentifier)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.figmaBackground
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                calendarGrid
                Spacer(minLength: 24)
                footer
            }
            .padding(.horizontal, 32)
            .padding(.top, 56)
            .padding(.bottom, 48)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .fontDesign(.default)
        .simultaneousGesture(returnToCurrentMonthGesture)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            monthButton(systemImage: "chevron.left", action: onPreviousMonth)

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onCurrentMonth?()
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(monthParts.month)
                        .font(.system(size: 21, weight: .medium, design: .serif))
                        .foregroundStyle(Color.figmaPrimaryText)
                    Text(monthParts.year)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.figmaMutedText)
                }
                .frame(width: 136, height: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Jump to current month")

            monthButton(systemImage: "chevron.right", action: onNextMonth)
        }
        .padding(.bottom, 46)
    }

    private func monthButton(systemImage: String, action: (() -> Void)?) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action?()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.figmaMonthControlIcon)
                .frame(width: 34, height: 34)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(systemImage == "chevron.left" ? "Previous month" : "Next month")
    }

    private var calendarGrid: some View {
        VStack(spacing: 28) {
            HStack(spacing: 8) {
                ForEach(Array(Self.weekdayLabels.enumerated()), id: \.offset) { _, label in
                    Text(label)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(Color.figmaMutedText)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 28) {
                ForEach(calendarDays, id: \.id) { day in
                    FigmaDayCell(day: day)
                }
            }
            .frame(height: dayGridHeight)
        }
        .frame(maxWidth: .infinity)
    }

    private var dayGridHeight: CGFloat {
        let rowHeight: CGFloat = 34
        let rowSpacing: CGFloat = 28
        let rows = max(1, Int(ceil(Double(calendarDays.count) / 7.0)))
        return CGFloat(rows) * rowHeight + CGFloat(rows - 1) * rowSpacing
    }

    private var returnToCurrentMonthGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.55)
            .onEnded { _ in
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onCurrentMonth?()
            }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(summary.presentDays)")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(Color.figmaPrimaryText)
                Text("days present")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(Color.figmaSecondaryText)
            }

            Text(workingDaysUnavailable ? "Working day data unavailable" : "Out of \(summary.workingDays) working days this month")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(Color.figmaMutedText)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.figmaRule)
                    Rectangle()
                        .fill(Color.figmaProgress)
                        .frame(width: proxy.size.width * progress)
                }
            }
            .frame(height: 1)
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private static let weekdayLabels = ["S", "M", "T", "W", "T", "F", "S"]
}

private struct FigmaDayCell: View {
    let day: DashboardCalendarDay

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                dateLabel
                holidayBadge
                    .offset(x: 9, y: -6)
            }
            .frame(width: 34, height: 24)

            marker
                .frame(width: 14, height: 8)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 34)
        .contentShape(Rectangle())
    }

    private var dateLabel: some View {
        Text("\(day.date)")
            .font(.system(size: 14, weight: dateWeight))
            .foregroundStyle(dateColor)
            .frame(width: 32, height: 22)
            .background(dateBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                if day.isToday {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .inset(by: 1)
                        .stroke(Color.figmaTodayStroke, lineWidth: 1)
                }
            }
    }

    private var dateBackground: AnyShapeStyle {
        if day.status == .present {
            AnyShapeStyle(
                LinearGradient(
                    colors: [Color.figmaPresentWash.opacity(0.22), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        } else {
            AnyShapeStyle(Color.clear)
        }
    }

    @ViewBuilder
    private var marker: some View {
        switch DashboardDayVisualSemantics.marker(for: day) {
        case .presentSignal:
            Capsule()
                .fill(Color.figmaPresentSignal.opacity(0.78))
                .frame(width: 12, height: 4)
        case .futureDot:
            Circle()
                .fill(Color.figmaFutureDot)
                .frame(width: 4, height: 4)
        case .incompleteRing:
            Circle()
                .stroke(Color.figmaIncompleteDot, lineWidth: 1)
                .frame(width: 7, height: 7)
        case .none:
            Color.clear
        }
    }

    private var dateWeight: Font.Weight {
        DashboardDayVisualSemantics.emphasizesDate(for: day) ? .semibold : .regular
    }

    private var dateColor: Color {
        if !day.isCurrentMonth {
            return Color.figmaOutOfMonthText
        }

        switch day.status {
        case .present:
            return Color.figmaProgress
        case .incomplete:
            return Color.figmaPrimaryText
        case .future:
            return Color.figmaMutedText
        case .empty:
            return Color.figmaSecondaryText
        }
    }

    @ViewBuilder
    private var holidayBadge: some View {
        switch DashboardDayVisualSemantics.badge(for: day) {
        case .none:
            EmptyView()
        case let .label(text, tone):
            Text(text)
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(tone == .holiday ? Color.figmaHolidayBadgeText : Color.figmaTransferBadgeText)
                .padding(.horizontal, 4)
                .frame(height: 16)
                .background(
                    tone == .holiday ? Color.figmaHolidayBadgeFill : Color.figmaTransferBadgeFill,
                    in: Capsule()
                )
        }
    }
}

private extension Color {
    static let figmaBackground = Color(light: .white, dark: Color(red: 11 / 255, green: 13 / 255, blue: 16 / 255))
    static let figmaPrimaryText = Color(light: .black, dark: Color(red: 244 / 255, green: 247 / 255, blue: 250 / 255))
    static let figmaMutedText = Color(light: Color(red: 156 / 255, green: 163 / 255, blue: 175 / 255), dark: Color(red: 116 / 255, green: 126 / 255, blue: 139 / 255))
    static let figmaSecondaryText = Color(light: Color(red: 75 / 255, green: 85 / 255, blue: 99 / 255), dark: Color(red: 188 / 255, green: 197 / 255, blue: 208 / 255))
    static let figmaOutOfMonthText = Color(light: Color(red: 229 / 255, green: 231 / 255, blue: 235 / 255), dark: Color(red: 43 / 255, green: 49 / 255, blue: 58 / 255))
    static let figmaFutureDot = Color(light: Color(red: 229 / 255, green: 231 / 255, blue: 235 / 255), dark: Color(red: 44 / 255, green: 50 / 255, blue: 59 / 255))
    static let figmaIncompleteDot = Color(light: Color(red: 156 / 255, green: 163 / 255, blue: 175 / 255), dark: Color(red: 132 / 255, green: 142 / 255, blue: 154 / 255))
    static let figmaRule = Color(light: Color(red: 243 / 255, green: 244 / 255, blue: 246 / 255), dark: Color(red: 31 / 255, green: 36 / 255, blue: 43 / 255))
    static let figmaProgress = Color(light: Color(red: 31 / 255, green: 41 / 255, blue: 55 / 255), dark: Color(red: 235 / 255, green: 239 / 255, blue: 245 / 255))
    static let figmaPopover = Color(light: Color(red: 249 / 255, green: 250 / 255, blue: 251 / 255), dark: Color(red: 25 / 255, green: 30 / 255, blue: 38 / 255))
    static let figmaBorder = Color(light: Color(red: 229 / 255, green: 231 / 255, blue: 235 / 255), dark: Color(red: 45 / 255, green: 52 / 255, blue: 62 / 255))
    static let figmaMonthControlIcon = Color(light: Color(red: 156 / 255, green: 163 / 255, blue: 175 / 255), dark: Color(red: 116 / 255, green: 126 / 255, blue: 139 / 255))
    static let figmaTodayStroke = Color(red: 99 / 255, green: 102 / 255, blue: 241 / 255).opacity(0.24)
    static let figmaPresentWash = Color(red: 99 / 255, green: 102 / 255, blue: 241 / 255)
    static let figmaPresentSignal = Color(light: Color(red: 31 / 255, green: 41 / 255, blue: 55 / 255), dark: Color(red: 235 / 255, green: 239 / 255, blue: 245 / 255))
    static let figmaHolidayBadgeFill = Color(light: Color(red: 254 / 255, green: 226 / 255, blue: 226 / 255), dark: Color(red: 74 / 255, green: 29 / 255, blue: 34 / 255))
    static let figmaHolidayBadgeText = Color(light: Color(red: 185 / 255, green: 28 / 255, blue: 28 / 255), dark: Color(red: 252 / 255, green: 165 / 255, blue: 165 / 255))
    static let figmaTransferBadgeFill = Color(light: Color(red: 241 / 255, green: 245 / 255, blue: 249 / 255), dark: Color(red: 35 / 255, green: 44 / 255, blue: 55 / 255))
    static let figmaTransferBadgeText = Color(light: Color(red: 71 / 255, green: 85 / 255, blue: 105 / 255), dark: Color(red: 203 / 255, green: 213 / 255, blue: 225 / 255))

    init(light: Color, dark: Color) {
        self.init(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}

// Placeholder initializer for display fixtures and unavailable holiday state.
extension MonthlySummary {
    init(placeholder monthIdentifier: String, presentDays: Int, workingDays: Int) {
        self.monthIdentifier = monthIdentifier
        self.presentDays = presentDays
        self.workingDays = workingDays
    }

    static func unavailable(monthIdentifier: String, presentDays: Int) -> MonthlySummary {
        MonthlySummary(placeholder: monthIdentifier, presentDays: presentDays, workingDays: 0)
    }
}

extension MonthlySummary {
    static let sample = MonthlySummary(placeholder: "2026-04", presentDays: 15, workingDays: 22)
}

private let sampleAttendanceDays: [AttendanceDay] = (1...15).map { day in
    AttendanceDay(
        dayIdentifier: String(format: "2026-04-%02d", day),
        arrivedAt: Date(timeIntervalSince1970: 1_743_462_000 + Double(day - 1) * 86_400),
        leftAt: Date(timeIntervalSince1970: 1_743_462_000 + Double(day - 1) * 86_400 + 32_400),
        totalDuration: 32_400,
        status: .present
    )
}

#Preview {
    DashboardView(summary: .sample, attendanceDays: sampleAttendanceDays)
}
