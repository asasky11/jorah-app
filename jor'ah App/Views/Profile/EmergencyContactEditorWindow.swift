import SwiftUI

/// بطاقة «أرقام هامة»: قائمة جهات اتصال (طبيب، صيدلية، قريب آخر...) مع إضافة أو تعديل أو حذف
/// أي رقم عبر نافذة وسطية. تُستخدم في شاشة «ملفي الطبي»، وتظهر النتيجة قابلة للاتصال في «بطاقتي».
struct EmergencyContactsCard: View {
    let contacts: [EmergencyContact]
    /// يفتح نافذة إضافة رقم جديد (تُعرض من جذر الشاشة عبر `emergencyContactEditor`).
    let onAdd: () -> Void
    /// يفتح نافذة تعديل رقم موجود.
    let onEdit: (EmergencyContact) -> Void

    var body: some View {
        FormCard(title: "أرقام هامة", symbolName: "phone.badge.plus", tint: JorahColor.tint) {
            if contacts.isEmpty {
                Text("أضف أرقام طبيب، صيدلية، أو قريب آخر لتظهر قابلة للاتصال في «بطاقتي» التي يعرضها المريض لمن يساعده.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 6)
            } else {
                ForEach(contacts) { contact in
                    EmergencyContactRow(contact: contact, onEdit: { onEdit(contact) })
                    if contact.id != contacts.last?.id {
                        FormDivider()
                    }
                }
                FormDivider()
            }

            Button {
                onAdd()
            } label: {
                Label("إضافة رقم هام", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.tint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
        }
        .animation(.spring(duration: 0.3), value: contacts)
    }
}

extension View {
    /// يعرض نافذتي إضافة وتعديل الرقم الهام في وسط الشاشة. يجب تطبيقه على جذر الشاشة
    /// (لا على البطاقة داخل قائمة التمرير) حتى تأخذ النافذة ارتفاع الشاشة كاملاً وتظهر حقولها.
    func emergencyContactEditor(
        contacts: Binding<[EmergencyContact]>,
        isAdding: Binding<Bool>,
        editingContact: Binding<EmergencyContact?>
    ) -> some View {
        self
            .centeredModal(isPresented: isAdding) {
                EmergencyContactEditorWindow(
                    existing: nil,
                    onSave: { contact in
                        contacts.wrappedValue.append(contact)
                        isAdding.wrappedValue = false
                    },
                    onDelete: nil,
                    onDismiss: { isAdding.wrappedValue = false }
                )
            }
            .centeredModal(item: editingContact) { contact in
                EmergencyContactEditorWindow(
                    existing: contact,
                    onSave: { updated in
                        if let index = contacts.wrappedValue.firstIndex(where: { $0.id == updated.id }) {
                            contacts.wrappedValue[index] = updated
                        }
                        editingContact.wrappedValue = nil
                    },
                    onDelete: {
                        contacts.wrappedValue.removeAll { $0.id == contact.id }
                        editingContact.wrappedValue = nil
                    },
                    onDismiss: { editingContact.wrappedValue = nil }
                )
            }
    }
}

/// صف رقم واحد: أيقونة التصنيف، الاسم والهاتف، والضغط على الصف يفتح التعديل.
private struct EmergencyContactRow: View {
    let contact: EmergencyContact
    let onEdit: () -> Void

    var body: some View {
        Button {
            onEdit()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: contact.role.symbolName)
                    .font(.body)
                    .foregroundStyle(JorahColor.tint)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(contact.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("\(contact.role.title) • \(contact.phone)")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityHint("تعديل الرقم الهام")
    }
}

/// نافذة وسطية لإدخال أو تعديل رقم هام: الاسم، التصنيف، ورقم الهاتف.
struct EmergencyContactEditorWindow: View {
    let existing: EmergencyContact?
    let onSave: (EmergencyContact) -> Void
    let onDelete: (() -> Void)?
    let onDismiss: () -> Void

    @State private var draft: EmergencyContact
    @State private var isConfirmingDelete = false

    init(existing: EmergencyContact?, onSave: @escaping (EmergencyContact) -> Void, onDelete: (() -> Void)?, onDismiss: @escaping () -> Void) {
        self.existing = existing
        self.onSave = onSave
        self.onDelete = onDelete
        self.onDismiss = onDismiss
        _draft = State(initialValue: existing ?? EmergencyContact())
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: existing == nil ? "إضافة رقم هام" : "تعديل الرقم", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "بيانات الرقم", symbolName: "phone.badge.plus", tint: JorahColor.tint) {
                        IconTextField(symbolName: "textformat", placeholder: "الاسم", text: $draft.name)
                            .adaptiveTextDirection(for: draft.name)
                        FormDivider()
                        FormRow(symbolName: "tag", title: "التصنيف") {
                            Picker("التصنيف", selection: $draft.role) {
                                ForEach(EmergencyContactRole.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                            .labelsHidden()
                        }
                        FormDivider()
                        AuthTextField(symbolName: "phone", placeholder: "رقم الهاتف", text: $draft.phone, contentType: .telephoneNumber, keyboard: .phonePad)
                    }

                    if onDelete != nil {
                        Button(role: .destructive) {
                            isConfirmingDelete = true
                        } label: {
                            Label("حذف هذا الرقم", systemImage: "trash")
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

            PrimaryButton(title: existing == nil ? "حفظ الرقم" : "حفظ التعديلات", symbolName: "checkmark") {
                var trimmed = draft
                trimmed.name = trimmed.name.trimmingCharacters(in: .whitespaces)
                trimmed.phone = trimmed.phone.trimmingCharacters(in: .whitespaces)
                onSave(trimmed)
            }
            .disabled(!draft.isValid)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .alert("حذف هذا الرقم؟", isPresented: $isConfirmingDelete) {
            Button("حذف", role: .destructive) { onDelete?() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("لن يظهر هذا الرقم بعد الآن في بطاقة المريض.")
        }
        .tint(JorahColor.tint)
    }
}

#Preview {
    @Previewable @State var contacts = [
        EmergencyContact(name: "د. سارة", role: .doctor, phone: "0551234567"),
        EmergencyContact(name: "صيدلية الحي", role: .pharmacy, phone: "0112345678"),
    ]
    @Previewable @State var isAdding = false
    @Previewable @State var editing: EmergencyContact?
    ZStack {
        AmbientBackground()
        ScrollView {
            EmergencyContactsCard(contacts: contacts, onAdd: { isAdding = true }, onEdit: { editing = $0 })
                .padding()
        }
    }
    .emergencyContactEditor(contacts: $contacts, isAdding: $isAdding, editingContact: $editing)
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

#Preview("نافذة الإضافة") {
    ZStack {
        AmbientBackground()
        CenteredModalContainer(onDismiss: {}) {
            EmergencyContactEditorWindow(existing: nil, onSave: { _ in }, onDelete: nil, onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
