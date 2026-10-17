import SwiftUI

/// نافذة وسطية يومية بلا أي حقل كتابة: المزاج، الأعراض، مكان الألم، وشدته من ١ إلى ١٠.
/// تعرض فوراً أي تعديل تلقائي سيطبَّق على الجدول، وتنبيهاً إن كانت شدة الألم تستدعي إبلاغ شريك الرعاية.
struct DailyCheckInWindow: View {
    /// جرعات اليوم القادمة، لمعاينة توصية إعادة الجدولة قبل الحفظ.
    let upcoming: [ReminderItem]
    let onSave: (DailyCheckIn) -> Void
    let onDismiss: () -> Void

    @State private var mood: Mood = .comfortable
    @State private var symptoms: Set<Symptom> = []
    @State private var bodyZone: BodyZone = .none
    @State private var painLevel: Int = 1

    private var showsPainScale: Bool { bodyZone != .none || !symptoms.isEmpty }

    private var draftCheckIn: DailyCheckIn {
        DailyCheckIn(id: UUID(), date: .now, mood: mood, symptoms: symptoms, bodyZone: bodyZone, painLevel: showsPainScale ? painLevel : nil)
    }

    private var suggestion: ScheduleAdvisor.RescheduleSuggestion? {
        ScheduleAdvisor.rescheduleSuggestion(for: draftCheckIn, upcoming: upcoming)
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "كيف تشعر اليوم؟", onCancel: onDismiss)

            FitOrScroll {
                VStack(alignment: .leading, spacing: JorahMetrics.cardSpacing) {
                    Text("اختر باللمس فقط؛ لا حاجة للكتابة.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)

                    FormCard(title: "١. حالتك النفسية الآن", symbolName: "face.smiling", tint: JorahColor.tint) {
                        MoodPicker(selection: $mood)
                    }

                    FormCard(title: "٢. هل تشعر بأي من هذه الأعراض؟", symbolName: "waveform.path.ecg", tint: JorahColor.warning) {
                        SymptomChips(selection: $symptoms)
                    }

                    FormCard(title: "٣. هل يوجد ألم أو وجع في مكان محدد؟", symbolName: "figure.stand", tint: JorahColor.appointment) {
                        BodyZonePicker(selection: $bodyZone)
                    }

                    if showsPainScale {
                        FormCard(title: "٤. شدة الألم أو الانزعاج (من ١ إلى ١٠)", symbolName: "gauge.with.dots.needle.50percent", tint: tint(forPain: painLevel)) {
                            PainScalePicker(level: $painLevel)
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if let suggestion {
                        AutoAdjustmentCard(suggestion: suggestion)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if draftCheckIn.isSeverePain {
                        Label("سيصل تنبيه فوري لشريك الرعاية بسبب شدة الألم.", systemImage: "bell.badge.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(JorahColor.alert)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(JorahColor.alert.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .transition(.opacity)
                    }
                }
                .padding(JorahMetrics.screenMargin)
                .animation(.spring(duration: 0.3), value: showsPainScale)
                .animation(.spring(duration: 0.3), value: suggestion)
                .animation(.spring(duration: 0.3), value: draftCheckIn.isSeverePain)
            }

            PrimaryButton(title: "حفظ", symbolName: "checkmark", tint: JorahColor.success) {
                onSave(draftCheckIn)
            }
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .tint(JorahColor.tint)
    }

    private func tint(forPain level: Int) -> Color {
        switch level {
        case 1...3: JorahColor.success
        case 4...6: JorahColor.warning
        default: JorahColor.alert
        }
    }
}

/// أربعة وجوه تعبيرية كبيرة للمزاج، اختيار واحد فقط.
private struct MoodPicker: View {
    @Binding var selection: Mood

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Mood.allCases, id: \.self) { mood in
                let isSelected = mood == selection
                Button {
                    selection = mood
                } label: {
                    VStack(spacing: 6) {
                        Text(mood.emoji).font(.system(size: 30))
                        Text(mood.title).font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 72)
                    .background(
                        isSelected ? AnyShapeStyle(JorahColor.tint) : AnyShapeStyle(Color.primary.opacity(0.06)),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(mood.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

/// رقائق أعراض متعددة الاختيار باللمس.
private struct SymptomChips: View {
    @Binding var selection: Set<Symptom>

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(Symptom.allCases, id: \.self) { symptom in
                let isSelected = selection.contains(symptom)
                Button {
                    if isSelected { selection.remove(symptom) } else { selection.insert(symptom) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        Text(symptom.title).font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                    .background(
                        isSelected ? AnyShapeStyle(JorahColor.warning) : AnyShapeStyle(Color.primary.opacity(0.06)),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

/// شرائح مكان الألم، اختيار واحد فقط، بتمرير أفقي.
private struct BodyZonePicker: View {
    @Binding var selection: BodyZone

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(BodyZone.allCases, id: \.self) { zone in
                    let isSelected = zone == selection
                    Button {
                        selection = zone
                    } label: {
                        Label(zone.title, systemImage: zone.symbolName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                            .padding(.horizontal, 14)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                            .background(
                                isSelected ? AnyShapeStyle(JorahColor.appointment) : AnyShapeStyle(Color.primary.opacity(0.06)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }
}

/// شبكة ١ إلى ١٠ ملوّنة (أخضر/ذهبي/مرجاني) لشدة الألم.
private struct PainScalePicker: View {
    @Binding var level: Int

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)

    var body: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(1...10, id: \.self) { value in
                    let isSelected = value == level
                    Button {
                        level = value
                    } label: {
                        Text("\(value)")
                            .font(.headline)
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                isSelected ? AnyShapeStyle(tint(for: value)) : AnyShapeStyle(Color.primary.opacity(0.06)),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel("شدة \(value) من 10")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            HStack {
                Label("بسيط", systemImage: "circle.fill").foregroundStyle(JorahColor.success)
                Spacer()
                Label("متوسط", systemImage: "circle.fill").foregroundStyle(JorahColor.warning)
                Spacer()
                Label("شديد", systemImage: "circle.fill").foregroundStyle(JorahColor.alert)
            }
            .font(.caption2.weight(.semibold))
        }
    }

    private func tint(for value: Int) -> Color {
        switch value {
        case 1...3: JorahColor.success
        case 4...6: JorahColor.warning
        default: JorahColor.alert
        }
    }
}

/// بطاقة تُظهر فوراً أي تعديل تلقائي سيُطبَّق على الجدول عند الحفظ.
private struct AutoAdjustmentCard: View {
    let suggestion: ScheduleAdvisor.RescheduleSuggestion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("التعديل الذكي التلقائي للجدول", systemImage: "sparkles")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(JorahColor.success)
            Text(suggestion.reason)
                .font(.footnote)
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(JorahColor.success.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            DailyCheckInWindow(
                upcoming: [ReminderItem(title: "دواء الضغط", detail: "", time: .now.addingTimeInterval(3600), type: .medication, status: .pending)],
                onSave: { _ in },
                onDismiss: {}
            )
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
