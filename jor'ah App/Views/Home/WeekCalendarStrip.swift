import SwiftUI

/// شريط التقويم الأسبوعي الأفقي (السبت إلى الجمعة) مع تنقّل أسبوعي بالسحب.
struct WeekCalendarStrip: View {
    @Binding var selectedDate: Date
    /// بدايات الأيام التي تحتوي على أحداث لعرض النقطة الملونة.
    let eventDays: Set<Date>

    @State private var visibleWeekOffset: Int? = 0

    private let calendar = Calendar.current
    private let weekOffsets = Array(-8...8)

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(weekOffsets, id: \.self) { offset in
                    WeekRow(
                        weekStart: weekStart(offset: offset),
                        selectedDate: $selectedDate,
                        eventDays: eventDays
                    )
                    .containerRelativeFrame(.horizontal)
                    .id(offset)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $visibleWeekOffset)
        .scrollIndicators(.hidden)
        .frame(height: JorahMetrics.calendarStripHeight)
    }

    /// يحسب يوم السبت الذي يبدأ به الأسبوع المطلوب نسبةً إلى الأسبوع الحالي.
    private func weekStart(offset: Int) -> Date {
        let today = calendar.startOfDay(for: .now)
        // weekday: الأحد = 1 ... السبت = 7، لذا السبت % 7 = 0.
        let daysSinceSaturday = calendar.component(.weekday, from: today) % 7
        let thisWeekStart = calendar.date(byAdding: .day, value: -daysSinceSaturday, to: today) ?? today
        return calendar.date(byAdding: .day, value: offset * 7, to: thisWeekStart) ?? thisWeekStart
    }
}

/// صف واحد يعرض أيام أسبوع كامل بعرض الشاشة.
private struct WeekRow: View {
    let weekStart: Date
    @Binding var selectedDate: Date
    let eventDays: Set<Date>

    private let calendar = Calendar.current

    private var days: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days, id: \.self) { day in
                DayCell(
                    date: day,
                    isSelected: calendar.isDate(day, inSameDayAs: selectedDate),
                    isToday: calendar.isDateInToday(day),
                    hasEvents: eventDays.contains(calendar.startOfDay(for: day))
                ) {
                    withAnimation(.spring(duration: 0.3)) {
                        selectedDate = day
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, JorahMetrics.screenMargin - 4)
    }
}

/// خلية يوم واحد: اسم اليوم، رقمه، ونقطة تدل على وجود أحداث.
private struct DayCell: View {
    let date: Date
    let isSelected: Bool
    let isToday: Bool
    let hasEvents: Bool
    let action: () -> Void

    /// رقم اليوم بالتقويم الميلادي دائماً، بغض النظر عن تقويم النظام.
    private static let dayStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).day()

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 6) {
                Text(date, format: .dateTime.weekday(.abbreviated))
                    .font(.caption2)
                    .foregroundStyle(isSelected ? Color.white.opacity(0.85) : JorahColor.textSecondary)
                Text(date, format: Self.dayStyle)
                    .font(.headline.weight(isSelected ? .bold : .semibold))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                Circle()
                    .fill(dotColor)
                    .frame(width: 5, height: 5)
            }
            .frame(width: JorahMetrics.dayCellWidth, height: 70)
            .background(
                RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                    .strokeBorder(isToday && !isSelected ? JorahColor.success : .clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(Text(date, format: .dateTime.weekday(.wide).day().month()))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var dotColor: Color {
        guard hasEvents else { return .clear }
        return isSelected ? .white : JorahColor.success
    }
}

#Preview {
    @Previewable @State var selected = Date.now
    WeekCalendarStrip(selectedDate: $selected, eventDays: [Calendar.current.startOfDay(for: .now)])
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .background(JorahColor.background)
}
