import SwiftUI

/// ورقة إجراءات الجرعة: كل ما يمكن للمريض فعله بجرعة حان وقتها، بأزرار كبيرة وبخطوة واحدة.
///
/// «أخذت الدواء»، «تأجيل» (بمدد مختلفة)، «تخطّي هذه الجرعة» (مع سبب اختياري)، «نفد المخزون»،
/// و«أوقفت الدواء بأمر الطبيب» (يُنهي جرعاته القادمة ويحفظ السبب والتاريخ ويبقي السجل).
/// كل إجراء يُحدِّث اللقطة المشتركة فيظهر على الجهاز الآخر (تطبيق أندرويد يعرض الورقة نفسها).
struct DoseActionsSheet: View {
    enum Step: Equatable {
        case main
        case snooze
        case skip
        case stop
    }

    let item: ReminderItem
    let model: HomeModel
    var initialStep: Step = .main
    /// يُستدعى لفتح شاشة تفاصيل الدواء بعد إغلاق الورقة (اختياري).
    var onOpenDetails: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var step: Step = .main
    @State private var skipReason: SkipReason?
    @State private var stopNote = ""
    @State private var isConfirmingOutOfStock = false

    private var medication: MedicationInfo? { model.medicationInfo(named: item.title) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    switch step {
                    case .main: mainStep
                    case .snooze: snoozeStep
                    case .skip: skipStep
                    case .stop: stopStep
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }
            .scrollIndicators(.hidden)
            .background(JorahColor.background)
            .navigationTitle(step == .main ? "خيارات الجرعة" : (step == .snooze ? "تأجيل" : (step == .skip ? "تخطّي الجرعة" : "إيقاف الدواء")))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                if step != .main {
                    ToolbarItem(placement: .navigation) {
                        Button("رجوع", systemImage: "chevron.forward") {
                            withAnimation(.spring(duration: 0.3)) { step = .main }
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("إغلاق", systemImage: "xmark") { dismiss() }
                }
            }
            .animation(.spring(duration: 0.3), value: step)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear { step = initialStep }
        .confirmationDialog("نفد المخزون؟", isPresented: $isConfirmingOutOfStock, titleVisibility: .visible) {
            Button("نعم، نفد") { finish { model.reportOutOfStock(item.id) } }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("ستُسجَّل هذه الجرعة متخطاة بسبب نفاد \(item.title)، ويُصفَّر مخزونه لنذكّرك بإعادة الصرف. الجرعات القادمة تبقى في الجدول.")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            if let medication {
                PillVisual(shape: medication.shape, color: medication.color, size: 44)
            } else {
                Image(systemName: "pills.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(JorahColor.primary, in: Circle())
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    if !item.detail.isEmpty {
                        Text(item.detail).lineLimit(1)
                        Text("•")
                    }
                    Text(item.time, format: .dateTime.hour().minute()).monospacedDigit()
                    if item.isOverdue(at: .now) {
                        Text("• متأخرة").foregroundStyle(JorahColor.alert)
                    }
                }
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: الخطوة الرئيسية

    private var mainStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("ماذا تريد أن تفعل بهذه الجرعة؟")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)

            PrimaryButton(title: "أخذت الدواء", symbolName: "checkmark.circle.fill", tint: JorahColor.success, height: 56) {
                finish { model.markTaken(item.id) }
            }

            HStack(spacing: 10) {
                ActionTile(title: "تأجيل", detail: "ذكّرني لاحقاً", symbolName: "clock.arrow.circlepath", tint: JorahColor.warning) {
                    step = .snooze
                }
                ActionTile(title: "تخطّي", detail: "هذه الجرعة فقط", symbolName: "forward.end", tint: JorahColor.textSecondary) {
                    step = .skip
                }
            }

            if item.isOverdue(at: .now) {
                Label("إن اقترب موعد الجرعة التالية فلا تضاعف الجرعة؛ تخطَّ هذه وتابع جدولك.", systemImage: "info.circle")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider().padding(.vertical, 2)

            Text("خيارات أخرى")
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.textSecondary)

            RowAction(title: "نفد المخزون", detail: "سجّل النفاد وذكّرني بإعادة الصرف", symbolName: "shippingbox", tint: JorahColor.warning) {
                isConfirmingOutOfStock = true
            }
            RowAction(title: "أوقفت الدواء بأمر الطبيب", detail: "يوقف الجرعات القادمة ويحفظ التاريخ والسبب", symbolName: "hand.raised", tint: JorahColor.alert) {
                step = .stop
            }
            if let onOpenDetails {
                RowAction(title: "تفاصيل الدواء", detail: "المخزون، الجدول، وسجل الالتزام", symbolName: "info.circle", tint: JorahColor.primary) {
                    dismiss()
                    onOpenDetails()
                }
            }
        }
    }

    // MARK: التأجيل

    private var snoozeStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("متى نذكّرك مجدداً؟")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
            if item.snoozeCount > 0 {
                Text(item.snoozeCount == 1 ? "أُجِّلت هذه الجرعة مرة." : "أُجِّلت هذه الجرعة \(item.snoozeCount) مرات.")
                    .font(.caption)
                    .foregroundStyle(JorahColor.warning)
            }
            ForEach(SnoozeOption.allCases) { option in
                let until = max(item.time, .now).addingTimeInterval(Double(option.minutes) * 60)
                RowAction(
                    title: "بعد \(option.title)",
                    detail: until.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(Locale(identifier: "ar"))),
                    symbolName: "clock",
                    tint: JorahColor.warning
                ) {
                    finish { model.snooze(item.id, minutes: option.minutes) }
                }
            }
        }
    }

    // MARK: التخطّي

    private var skipStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("لماذا تتخطّى هذه الجرعة؟ (اختياري)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
            FlowChips(reasons: SkipReason.patientChoices, selected: $skipReason)
            Text("تُسجَّل الجرعة متخطاة في سجل الالتزام ولا تؤثر على الجرعات القادمة.")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
            PrimaryButton(title: "تخطّي هذه الجرعة", symbolName: "forward.end.fill", tint: JorahColor.textSecondary, height: 52) {
                finish { model.skip(item.id, reason: skipReason) }
            }
        }
    }

    // MARK: الإيقاف بأمر الطبيب

    private var stopStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("إيقاف \(item.title) بأمر الطبيب")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.alert)
                Text("لن نذكّرك بجرعاته القادمة، وتُحذف من الجدول. يبقى الدواء وسجله في قائمة الأدوية مع تاريخ الإيقاف، ويمكنك استئنافه لاحقاً من صفحته.")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(JorahColor.alert.opacity(0.08), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))

            Text("ملاحظة (اختيارية): اسم الطبيب أو سبب الإيقاف")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
            TextField("مثال: د. أحمد – تغيير الخطة العلاجية", text: $stopNote, axis: .vertical)
                .lineLimit(2...4)
                .multilineTextAlignment(.trailing)
                .padding(12)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))

            PrimaryButton(title: "تأكيد الإيقاف", symbolName: "hand.raised.fill", tint: JorahColor.alert, height: 52) {
                finish { model.stopMedication(named: item.title, doseID: item.id, note: stopNote) }
            }
        }
    }

    private func finish(_ action: () -> Void) {
        action()
        dismiss()
    }
}

/// بلاطة إجراء كبيرة (نصف العرض) بأيقونة وعنوان وسطر توضيحي.
private struct ActionTile: View {
    let title: String
    let detail: String
    let symbolName: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: symbolName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(tint)
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(title)، \(detail)")
    }
}

/// صف إجراء بعرض كامل وارتفاع لمس مريح.
private struct RowAction: View {
    let title: String
    let detail: String
    let symbolName: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 36, height: 36)
                    .background(tint.opacity(0.12), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.backward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("\(title)، \(detail)")
    }
}

/// رقائق أسباب التخطّي، تُختار واحدة أو لا شيء.
private struct FlowChips: View {
    let reasons: [SkipReason]
    @Binding var selected: SkipReason?

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(reasons) { reason in
                let isSelected = selected == reason
                Button {
                    selected = isSelected ? nil : reason
                } label: {
                    Text(reason.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(isSelected ? JorahColor.textSecondary : Color.primary.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

#Preview {
    let model = HomeModel(items: ReminderItem.sampleItems())
    if let next = model.nextDue {
        DoseActionsSheet(item: next, model: model)
            .environment(\.locale, Locale(identifier: "ar"))
    }
}
