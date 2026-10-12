import SwiftUI

/// نافذة إضافة دواء (تظهر في وسط الشاشة): الاسم والجرعة، ثم الوقت والتكرار، ثم الأهمية.
struct AddMedicationView: View {
    let model: HomeModel
    let onDismiss: () -> Void

    @State private var name = ""
    @State private var dosage = ""
    /// أوقات الجرعات في اليوم؛ عددها هو عدد مرات الاستخدام.
    @State private var doseTimes: [Date] = ReminderItem.defaultDoseTimes(count: 1)
    @State private var repeatOption: RepeatOption = .daily
    @State private var selectedWeekdays: Set<Int> = []
    @State private var isCritical = false
    @State private var instruction: IntakeInstruction = .none
    @State private var pillShape: PillShape = .round
    @State private var pillColor: PillColor = .white
    @State private var isShowingHelp = false

    private var canSave: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespaces).isEmpty
        let hasDays = repeatOption != .weekdays || !selectedWeekdays.isEmpty
        return hasName && hasDays && !doseTimes.isEmpty
    }

    /// عدد الجرعات التي ستُجدول فعلياً بالإعدادات الحالية.
    private var scheduledCount: Int {
        ReminderItem.medicationOccurrences(
            title: "", detail: "", times: doseTimes,
            rule: repeatOption.rule(weekdays: selectedWeekdays), isCritical: false
        ).count
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "إضافة دواء", onCancel: onDismiss, onHelp: { isShowingHelp = true })

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "معلومات الدواء", symbolName: "pills.fill", tint: JorahColor.success) {
                        IconTextField(symbolName: "textformat", placeholder: "اسم الدواء (مثال: بنادول ٥٠٠ ملغ)", text: $name)
                        FormDivider()
                        IconTextField(symbolName: "scalemass", placeholder: "الجرعة (مثال: قرص واحد بعد الأكل)", text: $dosage)
                        FormDivider()
                        FormRow(symbolName: "fork.knife", title: "طريقة التناول") {
                            Picker("طريقة التناول", selection: $instruction) {
                                ForEach(IntakeInstruction.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                            .labelsHidden()
                        }
                    }

                    FormCard(title: "شكل الحبة ولونها", symbolName: "circle.hexagongrid.circle", tint: JorahColor.appointment) {
                        PillPicker(shape: $pillShape, color: $pillColor)
                    }

                    FormCard(title: "الوقت والتكرار", symbolName: "clock.fill", tint: JorahColor.warning) {
                        // اختيار عدد المرات يولّد العدد نفسه من أوقات الجرعات.
                        TimesPerDayPicker(count: doseTimes.count) { count in
                            withAnimation(.spring(duration: 0.3)) {
                                doseTimes = ReminderItem.defaultDoseTimes(count: count)
                            }
                        }

                        FormDivider()

                        DoseTimesList(times: $doseTimes)

                        FormDivider()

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

                        Text("سيُجدول \(scheduledCount) جرعة خلال الأسبوعين القادمين.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .padding(.top, 10)
                            .contentTransition(.numericText())
                    }
                    .animation(.spring(duration: 0.3), value: repeatOption)
                    .animation(.spring(duration: 0.3), value: doseTimes.count)

                    FormCard(title: "الأهمية", symbolName: "exclamationmark.circle.fill", tint: JorahColor.alert) {
                        Toggle(isOn: $isCritical) {
                            Label("دواء حرج (قلب، أنسولين…)", systemImage: "heart.text.square")
                                .foregroundStyle(JorahColor.textPrimary)
                        }
                        .tint(JorahColor.alert)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        Text("تظهر الأدوية الحرجة بلون التنبيه وتُرسل تنبيهاتها بأعلى أولوية.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            // زر الحفظ بالأخضر المريمي كما في مواصفات شاشة إضافة الدواء.
            PrimaryButton(title: "حفظ الدواء", symbolName: "checkmark", tint: JorahColor.success) { save() }
                .disabled(!canSave)
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
        }
        .alert("إرشادات سريعة", isPresented: $isShowingHelp) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("اكتب اسم الدواء كما يظهر على العبوة، ثم اختر عدد المرات في اليوم فتُحدَّد أوقات الجرعات تلقائياً ويمكنك تعديلها أو إضافة وقت مخصص.")
        }
        .tint(JorahColor.tint)
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedDosage = dosage.trimmingCharacters(in: .whitespaces)
        let occurrences = ReminderItem.medicationOccurrences(
            title: trimmedName,
            detail: trimmedDosage,
            times: doseTimes,
            rule: repeatOption.rule(weekdays: selectedWeekdays),
            isCritical: isCritical
        )
        // البطاقة التعريفية تُحفظ مع الجرعات لتظهر في تبويب الأدوية بمخزونها وشكلها.
        model.registerMedication(MedicationInfo(
            name: trimmedName,
            dosage: trimmedDosage,
            shape: pillShape,
            color: pillColor,
            instruction: instruction,
            isCritical: isCritical
        ))
        model.add(occurrences)
        onDismiss()
    }
}

/// خيارات التكرار المعروضة في المنتقي المقسّم.
enum RepeatOption: CaseIterable, Identifiable, Equatable {
    case once
    case daily
    case weekdays

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .once: "مرة واحدة"
        case .daily: "يومياً"
        case .weekdays: "أيام محددة"
        }
    }

    func rule(weekdays: Set<Int>) -> RepeatRule {
        switch self {
        case .once: .once
        case .daily: .daily
        case .weekdays: .weekdays(weekdays)
        }
    }
}

/// عدد مرات الاستخدام في اليوم (١ إلى ٤)؛ أي عدد آخر من الأوقات يُعرض كـ«مخصص».
private struct TimesPerDayPicker: View {
    let count: Int
    let onSelect: (Int) -> Void

    private let options = [1, 2, 3, 4]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "number.circle")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                Text("عدد المرات في اليوم")
                    .font(.body)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                if !options.contains(count) {
                    Text("مخصص (\(count))")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.warning)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(JorahColor.warning.opacity(0.14), in: Capsule())
                }
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            HStack(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    let isSelected = option == count
                    Button {
                        onSelect(option)
                    } label: {
                        VStack(spacing: 2) {
                            Text("\(option)")
                                .font(.headline)
                                .monospacedDigit()
                            Text(option == 1 ? "مرة" : (option == 2 ? "مرتان" : "مرات"))
                                .font(.caption2)
                        }
                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.warning) : AnyShapeStyle(Color.primary.opacity(0.06)),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("\(option) مرات في اليوم")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

/// قائمة أوقات الجرعات: منتقي وقت لكل جرعة، حذف أي وقت، وزر إضافة وقت مخصص.
private struct DoseTimesList: View {
    @Binding var times: [Date]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(times.indices), id: \.self) { index in
                HStack(spacing: 10) {
                    Image(systemName: "clock")
                        .font(.body)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(width: 24)
                    Text("الجرعة \(index + 1)")
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                    Spacer()
                    DatePicker("وقت الجرعة \(index + 1)", selection: $times[index], displayedComponents: .hourAndMinute)
                        .labelsHidden()
                    if times.count > 1 {
                        IconButton(symbolName: "minus.circle.fill", label: "حذف هذا الوقت", tint: JorahColor.alert) {
                            withAnimation(.spring(duration: 0.25)) {
                                _ = times.remove(at: index)
                            }
                        }
                        .padding(.trailing, -10)
                    }
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Button {
                withAnimation(.spring(duration: 0.25)) {
                    times.append(nextCustomTime())
                }
            } label: {
                Label("إضافة وقت مخصص", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.success)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .disabled(times.count >= 8)
        }
    }

    /// الوقت الجديد يأتي بعد آخر وقت بأربع ساعات، أو الساعة الثامنة صباحاً إن لم يوجد.
    private func nextCustomTime() -> Date {
        let calendar = Calendar.current
        guard let last = times.max(by: { $0.timeIntervalSinceReferenceDate < $1.timeIntervalSinceReferenceDate }) else {
            return calendar.date(bySettingHour: 8, minute: 0, second: 0, of: .now) ?? .now
        }
        return calendar.date(byAdding: .hour, value: 4, to: last) ?? last
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            AddMedicationView(model: HomeModel(items: ReminderItem.sampleItems()), onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

#Preview("الوقت والتكرار") {
    @Previewable @State var times = ReminderItem.defaultDoseTimes(count: 3)
    FormCard(title: "الوقت والتكرار", symbolName: "clock.fill", tint: JorahColor.warning) {
        TimesPerDayPicker(count: times.count) { times = ReminderItem.defaultDoseTimes(count: $0) }
        FormDivider()
        DoseTimesList(times: $times)
    }
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
    .preferredColorScheme(.dark)
}
