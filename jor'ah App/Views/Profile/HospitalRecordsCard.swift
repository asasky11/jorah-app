import SwiftUI

/// بطاقة «ملفاتي الطبية»: قائمة بأرقام الملفات الطبية المسجّلة لدى المستشفيات مع اسم كل جهة،
/// وإضافة أو تعديل أو حذف أي ملف عبر نافذة وسطية. تُستخدم في معالج الإعداد وفي شاشة «ملفي الطبي».
struct HospitalRecordsCard: View {
    let records: [HospitalRecord]
    /// يفتح نافذة إضافة ملف جديد (تُعرض من جذر الشاشة عبر `hospitalRecordEditor`).
    let onAdd: () -> Void
    /// يفتح نافذة تعديل ملف موجود.
    let onEdit: (HospitalRecord) -> Void

    @State private var copiedRecordID: HospitalRecord.ID?

    var body: some View {
        FormCard(title: "ملفاتي الطبية", symbolName: "folder.fill.badge.person.crop", tint: JorahColor.appointment) {
            if records.isEmpty {
                Text("أضف رقم ملفك الطبي في كل مستشفى تراجعه ليظهر مع مواعيدك ويسهل ذكره في الاستقبال.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 6)
            } else {
                ForEach(records) { record in
                    HospitalRecordRow(
                        record: record,
                        didCopy: copiedRecordID == record.id,
                        onCopy: { copy(record) },
                        onEdit: { onEdit(record) }
                    )
                    if record.id != records.last?.id {
                        FormDivider()
                    }
                }
                FormDivider()
            }

            Button {
                onAdd()
            } label: {
                Label("إضافة ملف طبي", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
        }
        .animation(.spring(duration: 0.3), value: records)
    }

    private func copy(_ record: HospitalRecord) {
        #if canImport(UIKit)
        UIPasteboard.general.string = record.fileNumber
        #endif
        withAnimation(.spring(duration: 0.25)) { copiedRecordID = record.id }
        Task {
            try? await Task.sleep(for: .seconds(2))
            if copiedRecordID == record.id {
                withAnimation(.spring(duration: 0.25)) { copiedRecordID = nil }
            }
        }
    }
}

extension View {
    /// يعرض نافذتي إضافة وتعديل الملف الطبي في وسط الشاشة. يجب تطبيقه على جذر الشاشة
    /// (لا على البطاقة داخل قائمة التمرير) حتى تأخذ النافذة ارتفاع الشاشة كاملاً وتظهر حقولها.
    func hospitalRecordEditor(
        records: Binding<[HospitalRecord]>,
        isAdding: Binding<Bool>,
        editingRecord: Binding<HospitalRecord?>
    ) -> some View {
        self
            .centeredModal(isPresented: isAdding) {
                HospitalRecordEditorWindow(
                    existing: nil,
                    onSave: { record in
                        records.wrappedValue.append(record)
                        isAdding.wrappedValue = false
                    },
                    onDelete: nil,
                    onDismiss: { isAdding.wrappedValue = false }
                )
            }
            .centeredModal(item: editingRecord) { record in
                HospitalRecordEditorWindow(
                    existing: record,
                    onSave: { updated in
                        if let index = records.wrappedValue.firstIndex(where: { $0.id == updated.id }) {
                            records.wrappedValue[index] = updated
                        }
                        editingRecord.wrappedValue = nil
                    },
                    onDelete: {
                        records.wrappedValue.removeAll { $0.id == record.id }
                        editingRecord.wrappedValue = nil
                    },
                    onDismiss: { editingRecord.wrappedValue = nil }
                )
            }
    }
}

/// صف ملف واحد: المستشفى ورقم الملف، زر نسخ الرقم، والضغط على الصف يفتح التعديل.
private struct HospitalRecordRow: View {
    let record: HospitalRecord
    let didCopy: Bool
    let onCopy: () -> Void
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button {
                onEdit()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "building.2")
                        .font(.body)
                        .foregroundStyle(JorahColor.appointment)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(record.hospitalName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("رقم الملف: \(record.fileNumber)")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(JorahColor.textSecondary)
                        if !record.notes.isEmpty {
                            Text(record.notes)
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityHint("تعديل الملف الطبي")

            IconButton(
                symbolName: didCopy ? "checkmark.circle.fill" : "doc.on.doc",
                label: didCopy ? "تم نسخ رقم الملف" : "نسخ رقم الملف",
                tint: didCopy ? JorahColor.success : JorahColor.textSecondary
            ) {
                onCopy()
            }
            .contentTransition(.symbolEffect(.replace))
        }
        .padding(.vertical, 4)
    }
}

/// نافذة وسطية لإدخال أو تعديل ملف طبي: اسم المستشفى، رقم الملف، وملاحظة اختيارية.
struct HospitalRecordEditorWindow: View {
    let existing: HospitalRecord?
    let onSave: (HospitalRecord) -> Void
    let onDelete: (() -> Void)?
    let onDismiss: () -> Void

    @State private var draft: HospitalRecord
    @State private var isConfirmingDelete = false

    init(existing: HospitalRecord?, onSave: @escaping (HospitalRecord) -> Void, onDelete: (() -> Void)?, onDismiss: @escaping () -> Void) {
        self.existing = existing
        self.onSave = onSave
        self.onDelete = onDelete
        self.onDismiss = onDismiss
        _draft = State(initialValue: existing ?? HospitalRecord())
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: existing == nil ? "إضافة ملف طبي" : "تعديل الملف الطبي", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "بيانات الملف", symbolName: "folder.fill.badge.person.crop", tint: JorahColor.appointment) {
                        IconTextField(symbolName: "building.2", placeholder: "اسم المستشفى أو المركز الصحي", text: $draft.hospitalName)
                            .adaptiveTextDirection(for: draft.hospitalName)
                        FormDivider()
                        IconTextField(symbolName: "number", placeholder: "رقم الملف الطبي", text: $draft.fileNumber)
                            .keyboardType(.numbersAndPunctuation)
                        FormDivider()
                        IconTextField(symbolName: "note.text", placeholder: "ملاحظة (العيادة أو الطبيب المتابع) اختياري", text: $draft.notes)
                            .adaptiveTextDirection(for: draft.notes)
                    }

                    Text("يظهر رقم الملف مع كل موعد تربطه بهذا المستشفى، ويمكنك نسخه عند الحجز أو في الاستقبال.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if onDelete != nil {
                        Button(role: .destructive) {
                            isConfirmingDelete = true
                        } label: {
                            Label("حذف هذا الملف", systemImage: "trash")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.alert)
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: existing == nil ? "حفظ الملف" : "حفظ التعديلات", symbolName: "checkmark") {
                var trimmed = draft
                trimmed.hospitalName = trimmed.hospitalName.trimmingCharacters(in: .whitespaces)
                trimmed.fileNumber = trimmed.fileNumber.trimmingCharacters(in: .whitespaces)
                trimmed.notes = trimmed.notes.trimmingCharacters(in: .whitespaces)
                onSave(trimmed)
            }
            .disabled(!draft.isValid)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .alert("حذف الملف الطبي؟", isPresented: $isConfirmingDelete) {
            Button("حذف", role: .destructive) { onDelete?() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("ستبقى مواعيدك كما هي، لكن لن يظهر معها رقم هذا الملف.")
        }
        .tint(JorahColor.tint)
    }
}

/// منتقي الملف الطبي داخل نموذج الموعد: «بدون» أو أحد ملفات المريض، مع إرشاد عند غيابها.
struct HospitalRecordPickerRow: View {
    let records: [HospitalRecord]
    @Binding var selectedID: UUID?

    var body: some View {
        if records.isEmpty {
            Label("أضف رقم ملفك الطبي من «ملفي» ليرتبط بالموعد ويظهر معه.", systemImage: "info.circle")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: JorahMetrics.minTouchTarget)
        } else {
            FormRow(symbolName: "folder.fill.badge.person.crop", title: "الملف الطبي") {
                Picker("الملف الطبي", selection: $selectedID) {
                    Text("بدون").tag(UUID?.none)
                    ForEach(records) { record in
                        Text(record.displayTitle).tag(UUID?.some(record.id))
                    }
                }
                .labelsHidden()
            }
            if let record = records.first(where: { $0.id == selectedID }) {
                Text("رقم الملف: \(record.fileNumber)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

#Preview {
    @Previewable @State var records = [
        HospitalRecord(hospitalName: "مستشفى الملك فهد", fileNumber: "1023456", notes: "عيادة القلب"),
        HospitalRecord(hospitalName: "مركز الرعاية الأولية – النزهة", fileNumber: "88-1203"),
    ]
    @Previewable @State var isAdding = false
    @Previewable @State var editing: HospitalRecord?
    ZStack {
        AmbientBackground()
        ScrollView {
            HospitalRecordsCard(records: records, onAdd: { isAdding = true }, onEdit: { editing = $0 })
                .padding()
        }
    }
    .hospitalRecordEditor(records: $records, isAdding: $isAdding, editingRecord: $editing)
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

#Preview("نافذة الإضافة") {
    ZStack {
        AmbientBackground()
        CenteredModalContainer(onDismiss: {}) {
            HospitalRecordEditorWindow(existing: nil, onSave: { _ in }, onDelete: nil, onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
