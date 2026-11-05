import SwiftUI

/// فلتر عرض التقويم: الكل، الأدوية فقط، أو المواعيد فقط.
enum CalendarFilter: CaseIterable, Identifiable, Equatable {
    case all
    case medications
    case appointments

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .all: "الكل"
        case .medications: "الأدوية"
        case .appointments: "المواعيد"
        }
    }

    var symbolName: String {
        switch self {
        case .all: "square.grid.2x2"
        case .medications: "pills"
        case .appointments: "stethoscope"
        }
    }

    func allows(_ type: ReminderType) -> Bool {
        switch self {
        case .all: true
        case .medications: type == .medication
        case .appointments: type == .appointment
        }
    }
}

/// شاشة التقويم الشهري: شبكة تفاعلية بنقاط ملونة، فلتر، ملخص الالتزام والتعارضات، وأحداث اليوم المختار.
struct CalendarView: View {
    let model: HomeModel
    @Binding var isDetailPresented: Bool

    @State private var displayedMonth: Date
    @State private var filter: CalendarFilter = .all
    @State private var openedAppointmentID: ReminderItem.ID?

    private static let gregorian = Calendar(identifier: .gregorian)

    init(model: HomeModel, isDetailPresented: Binding<Bool>) {
        self.model = model
        _isDetailPresented = isDetailPresented
        let start = Self.gregorian.dateInterval(of: .month, for: model.selectedDate)?.start ?? .now
        _displayedMonth = State(initialValue: start)
    }

    var body: some View {
        @Bindable var model = model

        NavigationStack {
            ZStack {
                AmbientBackground()

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        MonthHeader(month: displayedMonth, onPrevious: { shiftMonth(-1) }, onNext: { shiftMonth(1) }, onToday: goToToday)

                        CalendarFilterBar(selection: $filter)

                        MonthGrid(
                            month: displayedMonth,
                            selectedDate: $model.selectedDate,
                            eventTypesByDay: model.eventTypesByDay,
                            filter: filter,
                            onSelectOutsideMonth: { date in
                                displayedMonth = Self.gregorian.dateInterval(of: .month, for: date)?.start ?? date
                            }
                        )
                        .gesture(
                            DragGesture(minimumDistance: 30)
                                .onEnded { value in
                                    // في الواجهة العربية السحب لليسار يعني الشهر التالي.
                                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                                    shiftMonth(value.translation.width < 0 ? 1 : -1)
                                }
                        )

                        let monthAppointments = model.appointments(inMonthOf: displayedMonth)
                        MonthSummaryCard(
                            adherence: model.monthlyAdherence(for: displayedMonth),
                            appointmentsCount: monthAppointments.count
                        )

                        let conflicts = model.appointmentConflicts(among: monthAppointments)
                        if !conflicts.isEmpty {
                            ConflictsCard(conflicts: conflicts) { id in openedAppointmentID = id }
                        }

                        SelectedDaySection(
                            date: model.selectedDate,
                            medications: filter.allows(.medication) ? model.dayMedications : [],
                            appointments: filter.allows(.appointment) ? model.dayAppointments : [],
                            model: model,
                            onOpenAppointment: { id in openedAppointmentID = id }
                        )
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.vertical, 8)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .tabBarInset()
            }
            .navigationTitle("التقويم")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(item: $openedAppointmentID) { id in
                AppointmentDetailsView(model: model, itemID: id)
            }
        }
        .onChange(of: openedAppointmentID) {
            isDetailPresented = openedAppointmentID != nil
        }
        .tint(JorahColor.tint)
    }

    private func shiftMonth(_ delta: Int) {
        guard let next = Self.gregorian.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
        withAnimation(.spring(duration: 0.35)) { displayedMonth = next }
    }

    private func goToToday() {
        withAnimation(.spring(duration: 0.35)) {
            model.selectedDate = .now
            displayedMonth = Self.gregorian.dateInterval(of: .month, for: .now)?.start ?? .now
        }
    }
}

// MARK: - ترويسة الشهر

/// اسم الشهر والسنة بالميلادي مع الشهر الهجري المقابل، وأزرار السابق/التالي و«اليوم».
private struct MonthHeader: View {
    let month: Date
    let onPrevious: () -> Void
    let onNext: () -> Void
    let onToday: () -> Void

    @Environment(\.locale) private var locale

    private static let monthStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).month(.wide).year()
    private static let hijriStyle = Date.FormatStyle(calendar: Calendar(identifier: .islamicUmmAlQura)).month(.wide).year()

    /// يُنسَّق الهجري خارج SwiftUI لأن Text يستبدل التقويم عند وجود السنة.
    private var hijriText: String {
        month.formatted(Self.hijriStyle.locale(locale))
    }

    var body: some View {
        HStack(spacing: 8) {
            IconButton(symbolName: "chevron.right", label: "الشهر السابق", tint: JorahColor.textPrimary, action: onPrevious)

            VStack(spacing: 2) {
                Text(month, format: Self.monthStyle)
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                    .contentTransition(.numericText())
                Text(verbatim: hijriText)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .frame(maxWidth: .infinity)

            Button("اليوم") { onToday() }
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.success)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(JorahColor.success.opacity(0.14), in: Capsule())
                .buttonStyle(.pressable)

            IconButton(symbolName: "chevron.left", label: "الشهر التالي", tint: JorahColor.textPrimary, action: onNext)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .glassCard(cornerRadius: 16)
    }
}

/// شريط فلتر كبسولي: الكل / الأدوية / المواعيد.
private struct CalendarFilterBar: View {
    @Binding var selection: CalendarFilter

    var body: some View {
        HStack(spacing: 4) {
            ForEach(CalendarFilter.allCases) { option in
                let isActive = option == selection
                Button {
                    withAnimation(.spring(duration: 0.25)) { selection = option }
                } label: {
                    Label(option.title, systemImage: option.symbolName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isActive ? .white : JorahColor.textSecondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Capsule().fill(isActive ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(.clear)))
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
        }
        .padding(4)
        .frame(height: 44)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }
}

// MARK: - الشبكة الشهرية

/// شبكة الشهر: ترويسة أيام الأسبوع من السبت، ثم 6 صفوف × 7 أيام بنقاط الأحداث.
private struct MonthGrid: View {
    let month: Date
    @Binding var selectedDate: Date
    let eventTypesByDay: [Date: Set<ReminderType>]
    let filter: CalendarFilter
    let onSelectOutsideMonth: (Date) -> Void

    @Environment(\.locale) private var locale

    private static let gregorian = Calendar(identifier: .gregorian)
    private let orderedWeekdays = [7, 1, 2, 3, 4, 5, 6]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    /// 42 خلية تبدأ من السبت الذي يسبق أول الشهر أو يوافقه.
    private var cells: [Date] {
        let calendar = Self.gregorian
        guard let monthStart = calendar.dateInterval(of: .month, for: month)?.start else { return [] }
        let leading = calendar.component(.weekday, from: monthStart) % 7
        return (0..<42).compactMap { calendar.date(byAdding: .day, value: $0 - leading, to: monthStart) }
    }

    var body: some View {
        var localized = Self.gregorian
        localized.locale = locale
        let symbols = localized.veryShortWeekdaySymbols

        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(orderedWeekdays, id: \.self) { weekday in
                    Text(symbols[weekday - 1])
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(weekday == 6 ? JorahColor.success : JorahColor.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(cells, id: \.self) { date in
                    let dayStart = Calendar.current.startOfDay(for: date)
                    let types = (eventTypesByDay[dayStart] ?? []).filter { filter.allows($0) }
                    MonthDayCell(
                        date: date,
                        isInMonth: Self.gregorian.isDate(date, equalTo: month, toGranularity: .month),
                        isSelected: Calendar.current.isDate(date, inSameDayAs: selectedDate),
                        isToday: Calendar.current.isDateInToday(date),
                        hasMedication: types.contains(.medication),
                        hasAppointment: types.contains(.appointment)
                    ) {
                        withAnimation(.spring(duration: 0.25)) { selectedDate = date }
                        if !Self.gregorian.isDate(date, equalTo: month, toGranularity: .month) {
                            onSelectOutsideMonth(date)
                        }
                    }
                }
            }
        }
        .padding(12)
        .glassCard()
        .id(month)
        .transition(.opacity)
    }
}

/// خلية يوم: الرقم، ونقاط ملونة أسفله (أخضر أدوية، أزرق مواعيد).
private struct MonthDayCell: View {
    let date: Date
    let isInMonth: Bool
    let isSelected: Bool
    let isToday: Bool
    let hasMedication: Bool
    let hasAppointment: Bool
    let action: () -> Void

    private static let dayStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).day()

    var body: some View {
        Button {
            action()
        } label: {
            VStack(spacing: 4) {
                Text(date, format: Self.dayStyle)
                    .font(.callout.weight(isSelected || isToday ? .bold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(textColor)
                HStack(spacing: 3) {
                    Circle().fill(hasMedication ? (isSelected ? .white : JorahColor.success) : .clear).frame(width: 5, height: 5)
                    Circle().fill(hasAppointment ? (isSelected ? .white : JorahColor.appointment) : .clear).frame(width: 5, height: 5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? AnyShapeStyle(JorahColor.primary) : AnyShapeStyle(.clear))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(isToday && !isSelected ? JorahColor.success : .clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(Text(date, format: .dateTime.weekday(.wide).day().month()))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var textColor: Color {
        if isSelected { return .white }
        return isInMonth ? JorahColor.textPrimary : JorahColor.textSecondary.opacity(0.45)
    }
}

// MARK: - الملخص والتعارضات

/// نسبة الالتزام الدوائي خلال الشهر وعدد مواعيده.
private struct MonthSummaryCard: View {
    let adherence: (taken: Int, due: Int)
    let appointmentsCount: Int

    private var percent: Int {
        guard adherence.due > 0 else { return 0 }
        return Int((Double(adherence.taken) / Double(adherence.due) * 100).rounded())
    }

    var body: some View {
        HStack(spacing: 14) {
            DailyProgressRing(takenCount: adherence.taken, totalDoses: adherence.due)

            VStack(alignment: .leading, spacing: 4) {
                Text("الالتزام هذا الشهر")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text(adherence.due == 0
                     ? "لا توجد جرعات مستحقة في هذا الشهر بعد."
                     : "تناولت \(adherence.taken) من \(adherence.due) جرعة مستحقة (\(percent)٪).")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            VStack(spacing: 2) {
                Text("\(appointmentsCount)")
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.appointment)
                Text("مواعيد")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .frame(width: 56, height: 56)
            .background(JorahColor.appointment.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// تنبيه بالمواعيد المتقاربة التي قد تتعارض.
private struct ConflictsCard: View {
    let conflicts: [(first: ReminderItem, second: ReminderItem)]
    let onOpen: (ReminderItem.ID) -> Void

    private static let dayStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).weekday(.wide).day().month(.wide)

    var body: some View {
        FormCard(title: "تعارض في المواعيد", symbolName: "exclamationmark.triangle.fill", tint: JorahColor.alert) {
            ForEach(Array(conflicts.enumerated()), id: \.offset) { index, pair in
                Button {
                    onOpen(pair.first.id)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(pair.first.title) و\(pair.second.title)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        HStack(spacing: 4) {
                            Text(pair.first.time, format: Self.dayStyle)
                            Text("•")
                            Text(pair.first.time, format: .dateTime.hour().minute())
                            Text("و")
                            Text(pair.second.time, format: .dateTime.hour().minute())
                        }
                        .font(.caption)
                        .foregroundStyle(JorahColor.alert)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                if index < conflicts.count - 1 { FormDivider() }
            }
        }
    }
}

// MARK: - أحداث اليوم المختار

/// قائمة عمودية بأدوية ومواعيد اليوم المختار.
private struct SelectedDaySection: View {
    let date: Date
    let medications: [ReminderItem]
    let appointments: [ReminderItem]
    let model: HomeModel
    let onOpenAppointment: (ReminderItem.ID) -> Void

    private static let dayStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).weekday(.wide).day().month(.wide)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "list.bullet.rectangle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(width: 28, height: 28)
                    .background(JorahColor.tint.opacity(0.14), in: Circle())
                Text(date, format: Self.dayStyle)
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
            }

            if medications.isEmpty && appointments.isEmpty {
                Text("لا توجد أحداث في هذا اليوم")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 60)
            } else {
                VStack(spacing: 10) {
                    ForEach(medications) { item in
                        MedicationCard(item: item, model: model)
                    }
                    ForEach(appointments) { item in
                        AppointmentCard(item: item) { onOpenAppointment(item.id) }
                    }
                }
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

#Preview("الوضع الداكن") {
    CalendarView(model: HomeModel(items: ReminderItem.sampleItems()), isDetailPresented: .constant(false))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("الوضع الفاتح") {
    CalendarView(model: HomeModel(items: ReminderItem.sampleItems()), isDetailPresented: .constant(false))
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}
