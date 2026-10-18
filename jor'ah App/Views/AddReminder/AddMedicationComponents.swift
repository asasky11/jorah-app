import SwiftUI

/// مكوّنات شاشة إضافة الدواء المشتركة بين خطوات المسار التفاعلي (AddMedicationView).

/// بطاقة الجدولة الذكية: قرار الخوارزمية (آمن، تعديل آلي، تجميد)، المادة الفعالة،
/// الأوقات المقترحة بأسبابها مع زر تطبيقها، التعارضات، وما سيراه المريض من نصيحة مبسطة.
struct SmartScheduleCard: View {
    let analysis: ScheduleAnalysis
    /// الأوقات الحالية مطابقة للاقتراح (فيُعرض الزر كحالة لا كإجراء).
    var isApplied = false
    let onApplyTimes: () -> Void


    private var verdict: (title: String, symbolName: String, tint: Color) {
        switch analysis.verdict {
        case .safe: ("متابعة آمنة: لا تعارضات معروفة", "checkmark.shield.fill", JorahColor.success)
        case .adjusted: ("تعارض خفيف أو متوسط: عُدّلت الأوقات المقترحة آلياً", "arrow.triangle.2.circlepath", JorahColor.warning)
        case .frozen: ("تعارض حرج: ستُجمَّد الجدولة حتى مراجعة الطبيب", "hand.raised.fill", JorahColor.alert)
        }
    }

    var body: some View {
        FormCard(title: "الجدولة الذكية", symbolName: "brain.head.profile", tint: verdict.tint) {
            Label(verdict.title, systemImage: verdict.symbolName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(verdict.tint)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(verdict.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            FormDivider()

            if let entry = analysis.drug.entry {
                FormRow(symbolName: "atom", title: "المادة الفعالة") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(analysis.drug.displayIngredient ?? entry.ingredient)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(entry.drugClass.title)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
            } else {
                Label("لم يُتعرف على الدواء بعد؛ يحاول التطبيق التعرف عليه تلقائياً تحت حقل الاسم. الأوقات مقترحة من طريقة التناول وروتين المريض فقط.", systemImage: "questionmark.circle")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }

            FormDivider()

            VStack(alignment: .leading, spacing: 6) {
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
            }
            .padding(.vertical, 4)

            Button {
                onApplyTimes()
            } label: {
                Label(isApplied ? "الأوقات المقترحة مطبَّقة" : "تطبيق الأوقات المقترحة", systemImage: isApplied ? "checkmark.circle.fill" : "wand.and.stars")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(verdict.tint)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .background(verdict.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.pressable)
            .disabled(analysis.verdict == .frozen || isApplied)


            FormDivider()

            InteractionsList(interactions: analysis.interactions + analysis.contextWarnings, emptyText: "لا تعارضات معروفة مع الأدوية الحالية أو حالة المريض.")

            FormDivider()

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "person.fill")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ما سيراه المريض")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    Text(analysis.patientTip)
                        .font(.subheadline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
        }
    }
}

/// بطاقة حاسمة عند اكتشاف دواء بنفس المادة الفعالة أو نفس الغرض العلاجي لدواء نشط آخر؛
/// توقف الحفظ حتى يختار المستخدم أحد القرارين صراحة.
struct DuplicateAlertCard: View {
    let duplicate: DuplicateMatch
    let newDrugName: String
    var caregiverName: String? = nil
    let onReplace: () -> Void
    let onKeepExisting: () -> Void
    var onKeepBoth: () -> Void = {}
    var onAskCaregiver: () -> Void = {}

    @State private var isConfirmingKeepBoth = false

    var body: some View {
        FormCard(title: "تنبيه تشابه دوائي", symbolName: "shield.lefthalf.filled", tint: JorahColor.alert) {
            Label(duplicate.shortTitle, systemImage: "exclamationmark.triangle.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.alert)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(JorahColor.alert.opacity(0.12), in: Capsule())

            Text(duplicate.message)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)

            Label("لن يُحفظ الدواء حتى تختار أحد الخيارات أدناه. عند الشك، استشر الطبيب أو الاستشاري قبل الإضافة.", systemImage: "stethoscope")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, 6)


            Button(action: onReplace) {
                Label("استبدال (\(duplicate.existingName)) بـ(\(newDrugName))", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .background(JorahColor.alert, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.pressable)

            Button(action: onKeepExisting) {
                Text("الإبقاء على (\(duplicate.existingName)) وإلغاء هذا")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }
            .buttonStyle(.pressable)

            Button {
                isConfirmingKeepBoth = true
            } label: {
                Label("راجعت الطبيب: إضافة الاثنين معاً", systemImage: "checkmark.seal")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .background(JorahColor.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.pressable)

            if let caregiverName {
                Button(action: onAskCaregiver) {
                    Label("إبلاغ \(caregiverName) لمراجعة الطبيب", systemImage: "message")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
            }
        }
        .alert("إضافة الدواءين معاً؟", isPresented: $isConfirmingKeepBoth) {
            Button("نعم، بناءً على رأي الطبيب", role: .destructive, action: onKeepBoth)
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("سيُحفظ \(newDrugName) إلى جانب \(duplicate.existingName). افعل ذلك فقط إن أكد الطبيب أو الصيدلي أن الاثنين مقصودان معاً.")
        }
    }
}


/// صف التعرف التلقائي تحت حقل الاسم: شارة «تم التعرف» عند المطابقة المؤكدة، وإلا رقائق «هل تقصد؟»
/// بالمرشّحين الأقرب، وتبقى مخفية تماماً قبل الكتابة أو عند غياب أي مرشّح.
struct DrugRecognitionRow: View {
    let name: String
    let matches: [DrugMatch]
    let onPick: (DrugMatch) -> Void

    private var confident: DrugMatch? { matches.first { $0.isConfident } }

    var body: some View {
        if let confident {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.body)
                    .foregroundStyle(JorahColor.success)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text("تم التعرف تلقائياً")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    Text("\(confident.entry.ingredient) · \(confident.entry.drugClass.title)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .accessibilityElement(children: .combine)
            .transition(.opacity.combined(with: .move(edge: .top)))
        } else if !matches.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("هل تقصد؟", systemImage: "sparkle.magnifyingglass")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(matches) { match in
                            Button {
                                onPick(match)
                            } label: {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(match.matchedBrand)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(JorahColor.textPrimary)
                                    Text(match.entry.ingredient)
                                        .font(.caption2)
                                        .foregroundStyle(JorahColor.textSecondary)
                                }
                                .padding(.horizontal, 12)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                                .background(JorahColor.success.opacity(0.1), in: Capsule())
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel("اختيار \(match.matchedBrand)، \(match.entry.ingredient)")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            .padding(.vertical, 6)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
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
struct TimesPerDayPicker: View {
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
/// يحذّر حياً إن كان الوقت المختار (ولو يدوياً) مساءً أو ليلاً لدواء يُفضَّل تناوله صباحاً.
struct DoseTimesList: View {
    @Binding var times: [Date]
    let drugName: String
    let routine: DailyRoutine
    /// يُستدعى عند أي تعديل يدوي (تغيير وقت، حذف، إضافة) لإيقاف الاستبدال التلقائي بالاقتراح.
    var onManualEdit: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(times.indices), id: \.self) { index in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        Image(systemName: DayPeriod(date: times[index]).symbolName)
                            .font(.body)
                            .foregroundStyle(JorahColor.warning)
                            .frame(width: 24)
                            .accessibilityLabel(DayPeriod(date: times[index]).title)
                        Text("الجرعة \(index + 1)")
                            .font(.body)
                            .foregroundStyle(JorahColor.textPrimary)
                        Spacer()
                        DatePicker(
                            "وقت الجرعة \(index + 1)",
                            selection: Binding(
                                get: { times[index] },
                                set: { newValue in
                                    guard times.indices.contains(index), times[index] != newValue else { return }
                                    times[index] = newValue
                                    onManualEdit()
                                }
                            ),
                            displayedComponents: .hourAndMinute
                        )
                        .labelsHidden()
                        if times.count > 1 {
                            IconButton(symbolName: "minus.circle.fill", label: "حذف هذا الوقت", tint: JorahColor.alert) {
                                withAnimation(.spring(duration: 0.25)) {
                                    _ = times.remove(at: index)
                                    onManualEdit()
                                }
                            }
                            .padding(.trailing, -10)
                        }
                    }

                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    if let risk = eveningRisk(at: times[index]) {
                        Label(risk, systemImage: "moon.zzz.fill")
                            .font(.caption)
                            .foregroundStyle(JorahColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, 34)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            Button {
                withAnimation(.spring(duration: 0.25)) {
                    times.append(nextCustomTime())
                    onManualEdit()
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

    private func eveningRisk(at time: Date) -> String? {
        guard drugName.trimmingCharacters(in: .whitespaces).count >= 2 else { return nil }
        return ScheduleAdvisor.eveningRisk(for: drugName, at: DailyRoutine.minutes(of: time), routine: routine)
    }
}


#Preview("الوقت والتكرار") {
    @Previewable @State var times = ReminderItem.defaultDoseTimes(count: 3)
    FormCard(title: "الوقت والتكرار", symbolName: "clock.fill", tint: JorahColor.warning) {
        TimesPerDayPicker(count: times.count) { times = ReminderItem.defaultDoseTimes(count: $0) }
        FormDivider()
        DoseTimesList(times: $times, drugName: "فوروسيميد", routine: .standard)
    }
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
    .preferredColorScheme(.dark)
}

#Preview("تنبيه تشابه دوائي") {
    DuplicateAlertCard(
        duplicate: DuplicateMatch(existingName: "أوميبرازول", reason: .sameClass(.protonPumpInhibitor)),
        newDrugName: "نكسيوم",
        onReplace: {},
        onKeepExisting: {}
    )
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
    .preferredColorScheme(.dark)
}

/// سطر حالة الأوقات تحت القائمة: «مقترحة تلقائياً» أو «عدّلتها بنفسك» مع زر استعادة الاقتراح.
struct SuggestionStatusRow: View {
    let isUsingSuggested: Bool
    let hasManualTimes: Bool
    let onRestore: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            if isUsingSuggested {
                Label("الأوقات مقترحة تلقائياً حسب روتينك وطريقة التناول", systemImage: "sparkles")
                    .font(.caption)
                    .foregroundStyle(JorahColor.success)
            } else {
                Label(hasManualTimes ? "أوقات مخصصة من اختيارك" : "أوقات افتراضية", systemImage: "hand.tap")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                Spacer(minLength: 4)
                Button("استعادة الاقتراح", action: onRestore)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.tint)
                    .buttonStyle(.pressable)
            }
        }
        .frame(minHeight: 32)
        .fixedSize(horizontal: false, vertical: true)
        .animation(.spring(duration: 0.3), value: isUsingSuggested)
    }
}
