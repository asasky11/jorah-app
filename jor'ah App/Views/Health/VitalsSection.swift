import Charts
import SwiftUI

/// القياسات اليدوية في لوحة الصحة: نموذج إدخال (ضغط الدم، سكر الدم، الوزن) وبطاقة اتجاه لكل نوع.
/// تعمل مع أو بدون ربط صحتي، فهي البديل لمن لا يملك ساعة أو جهاز قياس متصلاً.
struct VitalsSection: View {
    let store: VitalsStore

    var body: some View {
        VitalEntryFormCard { kind, value, secondary, note in
            store.add(kind: kind, value: value, secondary: secondary, note: note)
        }
        ForEach(VitalKind.allCases) { kind in
            VitalTrendCard(kind: kind, entries: store.entries(of: kind)) { store.remove($0) }
        }
    }
}

/// إدخال قياس يدوي: نوع القياس، القيمة (والانبساطي للضغط)، وملاحظة اختيارية.
private struct VitalEntryFormCard: View {
    let onSave: (VitalKind, Double, Double?, String?) -> Void

    @State private var kind: VitalKind = .bloodPressure
    @State private var value = ""
    @State private var secondary = ""
    @State private var note = ""
    @State private var error: String?
    @State private var savedFlag = false
    @FocusState private var focusedField: Field?

    private enum Field { case value, secondary, note }

    var body: some View {
        FormCard(title: "تسجيل قياس يدوي", symbolName: "square.and.pencil", tint: JorahColor.success) {
            HStack(spacing: 8) {
                ForEach(VitalKind.allCases) { option in
                    let isSelected = option == kind
                    Button {
                        withAnimation(.spring(duration: 0.25)) {
                            kind = option
                            error = nil
                        }
                    } label: {
                        Label(option.title, systemImage: option.symbolName)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(
                                isSelected ? AnyShapeStyle(JorahColor.success) : AnyShapeStyle(Color.primary.opacity(0.06)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.bottom, 8)

            if kind == .bloodPressure {
                HStack(spacing: 10) {
                    NumberField(symbolName: "arrow.up", placeholder: "الانقباضي (١٢٠)", text: $value)
                        .focused($focusedField, equals: .value)
                    NumberField(symbolName: "arrow.down", placeholder: "الانبساطي (٨٠)", text: $secondary)
                        .focused($focusedField, equals: .secondary)
                }
            } else {
                NumberField(
                    symbolName: kind.symbolName,
                    placeholder: kind == .glucose ? "سكر الدم بالملغ/دل (مثال: ١١٠)" : "الوزن بالكيلوغرام (مثال: ٨٠)",
                    text: $value
                )
                .focused($focusedField, equals: .value)
            }
            FormDivider()
            IconTextField(symbolName: "text.bubble", placeholder: "ملاحظة (اختياري: صائم، بعد الدواء…)", text: $note)
                .focused($focusedField, equals: .note)
                .adaptiveTextDirection(for: note)

            Text("الوحدة: \(kind.unit)")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.top, 4)

            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.alert)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }

            PrimaryButton(title: "حفظ القياس", symbolName: "checkmark", tint: JorahColor.success, height: 48) { submit() }
                .disabled(value.trimmingCharacters(in: .whitespaces).isEmpty)
                .padding(.top, 10)
                .sensoryFeedback(.success, trigger: savedFlag)
        }
    }

    private func submit() {
        guard let parsed = VitalEntry.parseNumber(value) else {
            error = "أدخل قيمة رقمية صحيحة."
            return
        }
        var secondaryValue: Double?
        if kind == .bloodPressure {
            guard let parsedSecondary = VitalEntry.parseNumber(secondary) else {
                error = "أدخل الانقباضي والانبساطي معاً."
                return
            }
            secondaryValue = parsedSecondary
        }
        guard VitalEntry.isPlausible(kind: kind, value: parsed, secondary: secondaryValue) else {
            error = "القيمة خارج النطاق المعقول. تأكد من القراءة وأعد المحاولة."
            return
        }
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        onSave(kind, parsed, secondaryValue, trimmedNote.isEmpty ? nil : trimmedNote)
        value = ""
        secondary = ""
        note = ""
        error = nil
        focusedField = nil
        savedFlag.toggle()
    }
}

/// حقل رقمي بلوحة مفاتيح عشرية.
private struct NumberField: View {
    let symbolName: String
    let placeholder: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            TextField(placeholder, text: $text)
                .font(.body)
                .keyboardType(.decimalPad)
                .foregroundStyle(JorahColor.textPrimary)
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

/// بطاقة قياس يدوي: آخر قيمة كبيرة، رسم الاتجاه لآخر ١٤ قياساً، وآخر ٣ قياسات مع زر حذف.
private struct VitalTrendCard: View {
    let kind: VitalKind
    let entries: [VitalEntry]
    let onDelete: (VitalEntry.ID) -> Void

    private var latest: VitalEntry? { entries.first }

    private var tint: Color {
        switch latest?.level ?? .normal {
        case .high: JorahColor.alert
        case .elevated: JorahColor.warning
        case .normal: kind == .weight ? JorahColor.appointment : JorahColor.success
        }
    }

    var body: some View {
        FormCard(title: LocalizedStringKey(kind.title), symbolName: kind.symbolName, tint: tint) {
            if let latest {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(latest.formattedValue)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Text(kind.unit)
                        .font(.headline)
                        .foregroundStyle(JorahColor.textSecondary)
                    Spacer()
                    Text(latest.date, format: .relative(presentation: .named))
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .accessibilityElement(children: .combine)

                if let note = latest.levelNote {
                    Label(note, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(tint)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 4)
                }

                FormDivider()
                VitalTrendChart(kind: kind, entries: Array(entries.prefix(14).reversed()), tint: tint)
                FormDivider()

                ForEach(Array(entries.prefix(3).enumerated()), id: \.element.id) { index, entry in
                    HStack(spacing: 10) {
                        Image(systemName: "clock")
                            .font(.body)
                            .foregroundStyle(JorahColor.textSecondary)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.note ?? entry.date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                                .font(.subheadline)
                                .foregroundStyle(JorahColor.textPrimary)
                                .lineLimit(1)
                            Text(entry.date, format: .dateTime.hour().minute().day().month())
                                .font(.caption2)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        Spacer()
                        Text("\(entry.formattedValue) \(kind.unit)")
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.textPrimary)
                        IconButton(symbolName: "trash", label: "حذف القياس", tint: JorahColor.alert) {
                            withAnimation(.spring(duration: 0.3)) { onDelete(entry.id) }
                        }
                        .padding(.trailing, -10)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    if index < min(entries.count, 3) - 1 { FormDivider() }
                }
            } else {
                Text("لا قياس بعد. سجّل أول قياس من النموذج أعلاه.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
        }
    }
}

/// رسم اتجاه مبسّط لآخر القياسات؛ سلسلتان لضغط الدم (الانقباضي والانبساطي).
private struct VitalTrendChart: View {
    let kind: VitalKind
    /// بالترتيب الزمني (الأقدم أولاً).
    let entries: [VitalEntry]
    let tint: Color

    private struct Point: Identifiable {
        let id: String
        let series: String
        let date: Date
        let value: Double
    }

    private var points: [Point] {
        entries.flatMap { entry -> [Point] in
            if kind == .bloodPressure {
                return [
                    Point(id: "\(entry.id)-s", series: "الانقباضي", date: entry.date, value: entry.value),
                    Point(id: "\(entry.id)-d", series: "الانبساطي", date: entry.date, value: entry.secondary ?? 0)
                ]
            }
            return [Point(id: entry.id.uuidString, series: kind.title, date: entry.date, value: entry.value)]
        }
    }

    var body: some View {
        if entries.count < 2 {
            Text("سجّل قياسين على الأقل ليظهر الاتجاه.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        } else {
            Chart(points) { point in
                LineMark(x: .value("التاريخ", point.date), y: .value("القيمة", point.value))
                    .foregroundStyle(by: .value("السلسلة", point.series))
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                PointMark(x: .value("التاريخ", point.date), y: .value("القيمة", point.value))
                    .foregroundStyle(by: .value("السلسلة", point.series))
            }
            .chartForegroundStyleScale(kind == .bloodPressure ? ["الانقباضي": JorahColor.alert, "الانبساطي": JorahColor.appointment] : [kind.title: tint])
            .chartLegend(kind == .bloodPressure ? .visible : .hidden)
            .chartYScale(domain: .automatic(includesZero: false))
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3))
            }
            .frame(height: 140)
            .padding(.vertical, 6)
            .accessibilityLabel("اتجاه \(kind.title) لآخر \(entries.count) قياسات")
        }
    }
}

#Preview {
    let store = VitalsStore(defaults: UserDefaults(suiteName: "preview.vitals") ?? .standard)
    ScrollView {
        VStack(spacing: 14) {
            VitalsSection(store: store)
        }
        .padding()
    }
    .background(JorahColor.background)
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
