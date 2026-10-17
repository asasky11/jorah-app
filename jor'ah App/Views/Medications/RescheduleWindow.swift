import SwiftUI

/// نافذة تعديل جدولة دواء موجود: الأوقات اليومية (مع الاقتراح الذكي)، التكرار، وإزاحة سريعة للكل.
///
/// الحفظ يعيد توليد الجرعات القادمة فقط؛ السجل السابق (المأخوذ والمتخطى والفائت) يبقى كما هو.
struct RescheduleWindow: View {
    let model: HomeModel
    let info: MedicationInfo
    var profile: MedicalProfile? = nil
    let onSave: (MedicationSchedule) -> Void
    let onDismiss: () -> Void

    @State private var times: [Date]
    @State private var repeatOption: RepeatOption
    @State private var selectedWeekdays: Set<Int>
    @State private var onceDay: Date
    @State private var hasManualTimes = true

    private let calendar = Calendar.current

    init(model: HomeModel, info: MedicationInfo, profile: MedicalProfile? = nil, onSave: @escaping (MedicationSchedule) -> Void, onDismiss: @escaping () -> Void) {
        self.model = model
        self.info = info
        self.profile = profile
        self.onSave = onSave
        self.onDismiss = onDismiss
        let current = model.schedule(of: info.name) ?? MedicationSchedule(times: ReminderItem.defaultDoseTimes(count: 1), repeatRule: .daily)
        _times = State(initialValue: current.displayTimes())
        switch current.repeatRule {
        case .once(let day):
            _repeatOption = State(initialValue: .once)
            _onceDay = State(initialValue: max(day, Calendar.current.startOfDay(for: .now)))
            _selectedWeekdays = State(initialValue: [])
        case .daily:
            _repeatOption = State(initialValue: .daily)
            _onceDay = State(initialValue: Calendar.current.startOfDay(for: .now))
            _selectedWeekdays = State(initialValue: [])
        case .weekdays(let days):
            _repeatOption = State(initialValue: .weekdays)
            _onceDay = State(initialValue: Calendar.current.startOfDay(for: .now))
            _selectedWeekdays = State(initialValue: days)
        }
    }

    /// الاقتراح الذكي لهذا الدواء بعدد الأوقات الحالي، مع مراعاة الأدوية الأخرى.
    private var analysis: ScheduleAnalysis {
        let existing = model.medicationOverviews()
            .filter { $0.info.name != info.name }
            .map { ScheduleAdvisor.ExistingMedication(name: $0.info.name, dailyMinutes: $0.dailyTimes.map { DailyRoutine.minutes(of: $0) }) }
        return ScheduleAdvisor.analyze(name: info.name, instruction: info.instruction, dosesPerDay: times.count, profile: profile, existing: existing)
    }

    private var isUsingSuggested: Bool {
        Set(times.map { DailyRoutine.minutes(of: $0) }) == Set(analysis.suggestedTimes.map(\.minutes))
    }

    private var newSchedule: MedicationSchedule {
        let rule: ScheduleRepeat = switch repeatOption {
        case .once: .once(calendar.startOfDay(for: onceDay))
        case .daily: .daily
        case .weekdays: .weekdays(selectedWeekdays)
        }
        return MedicationSchedule(times: times, repeatRule: rule)
    }

    private var canSave: Bool {
        !times.isEmpty && (repeatOption != .weekdays || !selectedWeekdays.isEmpty)
    }

    /// الجرعات القادمة التي ستُستبدل.
    private var upcomingCount: Int {
        model.doses(of: info.name).filter { $0.status == .pending && $0.time > .now }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "تعديل الجدولة", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: LocalizedStringKey(info.name), symbolName: "clock.fill", tint: JorahColor.warning) {
                        TimesPerDayRow(count: times.count) { count in
                            withAnimation(.spring(duration: 0.3)) {
                                hasManualTimes = false
                                times = ReminderItem.defaultDoseTimes(count: count)
                            }
                        }

                        FormDivider()

                        DoseTimesList(times: $times, drugName: info.name, routine: profile?.routine ?? .standard) {
                            hasManualTimes = true
                        }

                        FormDivider()

                        // الاقتراح الذكي بأسبابه، وزر تطبيقه.
                        VStack(alignment: .leading, spacing: 6) {
                            Label("الاقتراح الذكي", systemImage: "sparkles")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(JorahColor.textSecondary)
                            ForEach(analysis.suggestedTimes) { suggestion in
                                HStack(alignment: .top, spacing: 10) {
                                    Text(suggestion.date(), format: .dateTime.hour().minute())
                                        .font(.subheadline.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(JorahColor.textPrimary)
                                        .frame(width: 72, alignment: .leading)
                                    Text(suggestion.reason)
                                        .font(.footnote)
                                        .foregroundStyle(JorahColor.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                            Button {
                                withAnimation(.spring(duration: 0.3)) {
                                    hasManualTimes = false
                                    times = analysis.suggestedTimes.map { $0.date() }
                                }
                            } label: {
                                Label(isUsingSuggested ? "الأوقات المقترحة مطبَّقة" : "تطبيق الأوقات المقترحة", systemImage: isUsingSuggested ? "checkmark.circle.fill" : "wand.and.stars")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.success)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: JorahMetrics.minTouchTarget)
                                    .background(JorahColor.success.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.pressable)
                            .disabled(isUsingSuggested)
                        }
                        .padding(.vertical, 4)
                    }
                    .animation(.spring(duration: 0.3), value: times.count)

                    FormCard(title: "إزاحة سريعة لكل الأوقات", symbolName: "arrow.left.arrow.right", tint: JorahColor.appointment) {
                        Text("أخِّر أو قدِّم كل الجرعات معاً مع الحفاظ على الفواصل بينها.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 8) {
                            ShiftChip(title: "−ساعة", minutes: -60) { shift($0) }
                            ShiftChip(title: "−٣٠ د", minutes: -30) { shift($0) }
                            ShiftChip(title: "+٣٠ د", minutes: 30) { shift($0) }
                            ShiftChip(title: "+ساعة", minutes: 60) { shift($0) }
                        }
                        .padding(.top, 8)
                    }

                    FormCard(title: "التكرار", symbolName: "repeat", tint: JorahColor.success) {
                        Picker("التكرار", selection: $repeatOption) {
                            ForEach(RepeatOption.allCases) { option in
                                Text(option.title).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.vertical, 6)

                        if repeatOption == .weekdays {
                            WeekdayChips(selection: $selectedWeekdays)
                                .padding(.top, 8)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        if repeatOption == .once {
                            DatePicker("اليوم", selection: $onceDay, in: calendar.startOfDay(for: .now)..., displayedComponents: .date)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        Text(upcomingCount > 0
                             ? "سيُستبدل \(upcomingCount) جرعة قادمة بالجدول الجديد؛ الجرعات السابقة وسجل الالتزام تبقى كما هي."
                             : "ستُولَّد الجرعات القادمة من الجدول الجديد.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 10)
                    }
                    .animation(.spring(duration: 0.3), value: repeatOption)
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: "حفظ الجدول الجديد", symbolName: "checkmark", tint: JorahColor.success) {
                onSave(newSchedule)
            }
            .disabled(!canSave)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }

    private func shift(_ minutes: Int) {
        withAnimation(.spring(duration: 0.25)) {
            hasManualTimes = true
            times = times.map { calendar.date(byAdding: .minute, value: minutes, to: $0) ?? $0 }
        }
    }
}

/// عدد المرات في اليوم كصف مضغوط (١ إلى ٤).
private struct TimesPerDayRow: View {
    let count: Int
    let onSelect: (Int) -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "number.circle")
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text("المرات في اليوم")
                .font(.body)
                .foregroundStyle(JorahColor.textPrimary)
            Spacer()
            HStack(spacing: 6) {
                ForEach([1, 2, 3, 4], id: \.self) { option in
                    let isSelected = option == count
                    Button {
                        onSelect(option)
                    } label: {
                        Text("\(option)")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(
                                isSelected ? AnyShapeStyle(JorahColor.warning) : AnyShapeStyle(Color.primary.opacity(0.06)),
                                in: Circle()
                            )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("\(option) مرات في اليوم")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

private struct ShiftChip: View {
    let title: String
    let minutes: Int
    let onShift: (Int) -> Void

    var body: some View {
        Button {
            onShift(minutes)
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(JorahColor.appointment)
                .frame(maxWidth: .infinity)
                .frame(height: JorahMetrics.minTouchTarget)
                .background(JorahColor.appointment.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(minutes < 0 ? "تقديم \(-minutes) دقيقة" : "تأخير \(minutes) دقيقة")
    }
}

#Preview {
    let model = HomeModel(items: ReminderItem.sampleItems())
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            RescheduleWindow(model: model, info: model.medications[0], onSave: { _ in }, onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
