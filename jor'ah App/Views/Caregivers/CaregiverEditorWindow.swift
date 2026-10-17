import PhotosUI
import SwiftUI

/// نافذة مركزية لإضافة شريك رعاية أو تعديل صلاحياته وتنبيهاته.
struct CaregiverEditorWindow: View {
    let existing: Caregiver?
    let onSave: (Caregiver) -> Void
    let onRemove: (() -> Void)?
    let onDismiss: () -> Void

    @State private var name: String
    @State private var relation: CaregiverRelation
    @State private var phone: String
    @State private var role: CaregiverRole
    @State private var notifications: CaregiverNotifications
    @State private var photoData: Data?
    @State private var photoSelection: PhotosPickerItem?
    @State private var isConfirmingRemoval = false


    init(existing: Caregiver?, onSave: @escaping (Caregiver) -> Void, onRemove: (() -> Void)?, onDismiss: @escaping () -> Void) {
        self.existing = existing
        self.onSave = onSave
        self.onRemove = onRemove
        self.onDismiss = onDismiss
        _name = State(initialValue: existing?.name ?? "")
        _relation = State(initialValue: existing?.relation ?? .son)
        _phone = State(initialValue: existing?.phone ?? "")
        _role = State(initialValue: existing?.role ?? .viewOnly)
        _notifications = State(initialValue: existing?.notifications ?? CaregiverNotifications())
        _photoData = State(initialValue: existing?.photoData)
    }


    private var isEditing: Bool { existing != nil }
    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: isEditing ? "صلاحيات الشريك" : "إضافة شريك رعاية", onCancel: onDismiss)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    if let existing {
                        HStack(spacing: 12) {
                            CaregiverAvatar(initial: existing.initial, isActive: existing.status == .active, size: 52)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(existing.name)
                                    .font(.headline)
                                    .foregroundStyle(JorahColor.textPrimary)
                                CaregiverStatusChip(status: existing.status)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 4)
                    }

                    FormCard(title: "بيانات الشريك", symbolName: "person.fill", tint: JorahColor.tint) {
                        // صورة الوجه تظهر للمريض في لوحة الاتصال بالوجوه وفي رسائل الطمأنة.
                        HStack(spacing: 12) {
                            PhotosPicker(selection: $photoSelection, matching: .images) {
                                ZStack(alignment: .bottomTrailing) {
                                    FamilyFace(photoData: photoData, initial: String(name.prefix(1)), size: 64)
                                    Image(systemName: "camera.fill")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 24, height: 24)
                                        .background(JorahColor.primary, in: Circle())
                                }
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel(photoData == nil ? "إضافة صورة الشريك" : "تغيير صورة الشريك")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("صورة الوجه")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text("يراها المريض في شاشته المبسّطة ويتصل بلمسة عليها.")
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        .onChange(of: photoSelection) {
                            guard let photoSelection else { return }
                            Task { photoData = await ProfileImageLoader.thumbnailData(from: photoSelection, maxSize: 240) }
                        }
                        FormDivider()
                        IconTextField(symbolName: "textformat", placeholder: "الاسم", text: $name)
                            .adaptiveTextDirection(for: name)
                        FormDivider()

                        FormRow(symbolName: "heart.circle", title: "صلة القرابة") {
                            Picker("صلة القرابة", selection: $relation) {
                                ForEach(CaregiverRelation.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                            .labelsHidden()
                        }
                        FormDivider()
                        AuthTextField(symbolName: "phone", placeholder: "رقم الجوال (للاتصال السريع)", text: $phone, contentType: .telephoneNumber, keyboard: .phonePad)
                    }

                    FormCard(title: "الصلاحية", symbolName: "lock.shield.fill", tint: JorahColor.appointment) {
                        Picker("الصلاحية", selection: $role) {
                            ForEach(CaregiverRole.allCases) { option in
                                Text(option.shortTitle).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.vertical, 6)
                        Text(role == .viewOnly
                             ? "يرى الجدول وحالة الجرعات دون أي تعديل."
                             : "صلاحية التعديل عن بُعد قيد التطوير؛ لا يمكن للشريك حالياً تعديل الأدوية أو المواعيد.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    FormCard(title: "التنبيهات التي تصله", symbolName: "bell.badge.fill", tint: JorahColor.warning) {
                        NotificationToggle(title: "تأخر الجرعة ٣٠ دقيقة دون تأكيد", symbolName: "exclamationmark.triangle", isOn: $notifications.doseLate, tint: JorahColor.alert)
                        FormDivider()
                        NotificationToggle(title: "تأكيد تناول كل جرعة", symbolName: "checkmark.circle", isOn: $notifications.doseTaken, tint: JorahColor.success)
                        FormDivider()
                        NotificationToggle(title: "المواعيد الطبية القادمة", symbolName: "calendar", isOn: $notifications.appointments, tint: JorahColor.appointment)
                        FormDivider()
                        NotificationToggle(title: "الخروج من النطاق الآمن (الوضع المبسّط)", symbolName: "location.circle", isOn: $notifications.safeZoneExit, tint: JorahColor.warning)
                        FormDivider()
                        NotificationToggle(title: "قرب انتهاء دواء محدد المدة", symbolName: "hourglass", isOn: $notifications.courseEnding, tint: JorahColor.warning)
                    }

                    if onRemove != nil {
                        Button(role: .destructive) {
                            isConfirmingRemoval = true
                        } label: {
                            Label("إزالة الشريك", systemImage: "person.badge.minus")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.alert)
                                .frame(maxWidth: .infinity)
                                .frame(height: JorahMetrics.minTouchTarget)
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: isEditing ? "حفظ الصلاحيات" : "إرسال الدعوة", symbolName: isEditing ? "checkmark" : "paperplane.fill") {
                save()
            }
            .disabled(!canSave)
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .alert("إزالة الشريك؟", isPresented: $isConfirmingRemoval) {
            Button("إزالة", role: .destructive) { onRemove?() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("لن يتمكن من متابعة جدولك أو تلقي تنبيهاتك بعد الآن.")
        }
    }

    private func save() {
        var caregiver = existing ?? Caregiver(name: "", relation: relation)
        caregiver.name = name.trimmingCharacters(in: .whitespaces)
        caregiver.relation = relation
        caregiver.phone = phone.trimmingCharacters(in: .whitespaces)
        caregiver.role = role
        caregiver.notifications = notifications
        caregiver.photoData = photoData
        onSave(caregiver)

    }
}

/// مفتاح تنبيه واحد بأيقونة ملونة.
private struct NotificationToggle: View {
    let title: LocalizedStringKey
    let symbolName: String
    @Binding var isOn: Bool
    let tint: Color

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 10) {
                Image(systemName: symbolName)
                    .font(.body)
                    .foregroundStyle(tint)
                    .frame(width: 24)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textPrimary)
            }
        }
        .tint(JorahColor.success)
        .frame(minHeight: JorahMetrics.minTouchTarget)
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            CaregiverEditorWindow(existing: Caregiver.samples[0], onSave: { _ in }, onRemove: {}, onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
