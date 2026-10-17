import SwiftUI

/// شاشة تفاصيل الموعد الطبي: الطبيب والعيادة، الموقع والتوجيه، التعليمات والتنبيه المسبق،
/// المرفقات الطبية، وشريط إجراءات سفلي (تعديل، تنبيه، مشاركة، إلغاء).
struct AppointmentDetailsView: View {
    let model: HomeModel
    let itemID: ReminderItem.ID

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openInMaps) private var openInMaps
    /// الملف الطبي للمريض، لعرض المستشفى ورقم الملف المرتبطين بالموعد.
    @Environment(ProfileModel.self) private var profileModel: ProfileModel?

    @State private var editingItem: ReminderItem?
    @State private var isPickingLeadTime = false
    @State private var isConfirmingCancel = false
    @State private var previewAttachment: Attachment?

    private var isShowingWindow: Bool {
        editingItem != nil || isPickingLeadTime || previewAttachment != nil
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            if let item = model.item(withID: itemID) {
                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        AppointmentHeroCard(
                            title: item.title,
                            detail: item.detail,
                            time: item.time
                        )

                        if let record = hospitalRecord(for: item) {
                            HospitalRecordCard(record: record)
                        }

                        if let location = item.location, !location.isEmpty {
                            LocationCard(location: location) {
                                openDirections(to: location)
                            }
                        }

                        InstructionsCard(
                            notes: item.notes,
                            leadTime: ReminderLeadTime.matching(item.reminderLeadTime)
                        ) {
                            isPickingLeadTime = true
                        }

                        AttachmentsSection(
                            attachments: item.attachments,
                            onAdd: { attachment in model.addAttachment(attachment, to: itemID) },
                            onRemove: { attachmentID in model.removeAttachment(attachmentID, from: itemID) },
                            onPreview: { attachment in previewAttachment = attachment }
                        )
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.top, 8)
                    .padding(.bottom, 120)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .safeAreaInset(edge: .bottom) {
                    AppointmentActionBar(
                        shareText: shareText(for: item),
                        onEdit: { editingItem = item },
                        onReminder: { isPickingLeadTime = true },
                        onCancel: { isConfirmingCancel = true }
                    )
                }
            } else {
                ContentUnavailableView("تم إلغاء هذا الموعد", systemImage: "calendar.badge.minus")
            }
        }
        .navigationTitle("تفاصيل الموعد")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            // زر المشاركة في الجهة اليسرى من الترويسة كما في المواصفات.
            if let item = model.item(withID: itemID) {
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(item: shareText(for: item)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("مشاركة تفاصيل الموعد")
                }
            }
        }
        .toolbar(isShowingWindow ? .hidden : .visible, for: .navigationBar)
        .centeredModal(item: $editingItem) { item in
            AddAppointmentView(model: model, existing: item, profile: profileModel?.profile, onDismiss: { editingItem = nil })
        }
        .centeredModal(isPresented: $isPickingLeadTime) {
            LeadTimePickerWindow(
                selection: ReminderLeadTime.matching(model.item(withID: itemID)?.reminderLeadTime),
                onSelect: { option in
                    model.setReminderLeadTime(option.interval, for: itemID)
                    isPickingLeadTime = false
                },
                onDismiss: { isPickingLeadTime = false }
            )
        }
        .centeredModal(item: $previewAttachment) { attachment in
            AttachmentPreviewWindow(
                attachment: attachment,
                onDelete: {
                    model.removeAttachment(attachment.id, from: itemID)
                    previewAttachment = nil
                },
                onDismiss: { previewAttachment = nil }
            )
        }
        .alert("إلغاء الموعد؟", isPresented: $isConfirmingCancel) {
            Button("إلغاء الموعد", role: .destructive) {
                model.remove(itemID)
                dismiss()
            }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("سيُحذف الموعد ومرفقاته من جدولك ولن تصلك تنبيهاته.")
        }
        .tint(JorahColor.tint)
    }

    /// يعرض اختيار خرائط Apple أو Google ثم يفتح التوجيه بالسيارة إلى عنوان العيادة.
    private func openDirections(to location: String) {
        openInMaps(.directions(to: location, mode: .driving))
    }

    private func hospitalRecord(for item: ReminderItem) -> HospitalRecord? {
        profileModel?.profile?.hospitalRecord(id: item.hospitalRecordID)
    }

    private func shareText(for item: ReminderItem) -> String {
        let style = Date.FormatStyle(date: .complete, time: .shortened, locale: Locale(identifier: "ar"))
        var lines = ["📅 موعد: \(item.title)"]
        if !item.detail.isEmpty { lines.append("👨‍⚕️ \(item.detail)") }
        lines.append("🕒 \(item.time.formatted(style))")
        if let record = hospitalRecord(for: item) { lines.append("🗂️ \(record.summaryLine)") }
        if let location = item.location, !location.isEmpty { lines.append("📍 \(location)") }
        if let notes = item.notes, !notes.isEmpty { lines.append("📝 \(notes)") }
        lines.append("— من تطبيق جرعة")
        return lines.joined(separator: "\n")
    }
}

// MARK: - بطاقة الطبيب والعيادة

/// البطاقة العلوية: نوع الموعد، الطبيب والتخصص، حالة الموعد، وكبسولات اليوم والوقت.
private struct AppointmentHeroCard: View {
    let title: String
    let detail: String
    let time: Date

    private static let dayStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian))
        .weekday(.wide).day().month(.wide)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "stethoscope")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(JorahColor.appointment, in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(JorahColor.textPrimary)
                    if !detail.isEmpty {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }

                Spacer(minLength: 0)

                AppointmentStatusChip(time: time)
            }

            HStack(spacing: 10) {
                InfoCapsule(symbolName: "calendar", text: Text(time, format: Self.dayStyle))
                InfoCapsule(symbolName: "clock", text: Text(time, format: .dateTime.hour().minute()))
            }

            CountdownText(time: time)
        }
        .padding(JorahMetrics.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

/// كبسولة زجاجية بأيقونة ونص قصير.
private struct InfoCapsule: View {
    let symbolName: String
    let text: Text

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.appointment)
            text
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(JorahColor.textPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.06), in: Capsule())
    }
}

/// حالة الموعد: اليوم / قادم / منتهي.
private struct AppointmentStatusChip: View {
    let time: Date

    private var state: (title: LocalizedStringKey, tint: Color) {
        if time < .now { return ("منتهي", JorahColor.textSecondary) }
        if Calendar.current.isDateInToday(time) { return ("اليوم", JorahColor.warning) }
        return ("قادم", JorahColor.success)
    }

    var body: some View {
        Text(state.title)
            .font(.caption.weight(.bold))
            .foregroundStyle(state.tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(state.tint.opacity(0.14), in: Capsule())
    }
}

/// الوقت المتبقي للموعد، يتحدث كل دقيقة.
private struct CountdownText: View {
    let time: Date

    var body: some View {
        TimelineView(.everyMinute) { context in
            if time > context.date {
                Label {
                    Text("يبدأ \(Text(time, style: .relative)) من الآن")
                } icon: {
                    Image(systemName: "hourglass")
                }
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
            } else {
                Label("انتهى وقت هذا الموعد", systemImage: "checkmark.circle")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
            }
        }
    }
}

// MARK: - الموقع

/// بطاقة الموقع: عنوان العيادة وزر «بدء التوجيه» يعرض اختيار خرائط Apple أو Google.
private struct LocationCard: View {
    let location: String
    let onNavigate: () -> Void

    /// يُقرأ هنا ليُعاد رسم التلميح فور تغيير التفضيل من الإعدادات أو نافذة الاختيار.
    @AppStorage(MapsPreference.storageKey) private var preferenceRaw = MapsPreference.askEveryTime.rawValue

    private var hint: (text: String, symbolName: String) {
        let preference = MapsPreference(rawValue: preferenceRaw) ?? .askEveryTime
        if let provider = preference.fixedProvider {
            return ("يفتح في \(provider.title)", provider.symbolName)
        }
        return ("ستختار بين خرائط Apple وGoogle عند الضغط", "map")
    }

    var body: some View {
        FormCard(title: "الموقع", symbolName: "mappin.and.ellipse", tint: JorahColor.success) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "building.2")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                Text(location)
                    .font(.body)
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)

            PrimaryButton(
                title: "بدء التوجيه",
                symbolName: "location.fill",
                tint: JorahColor.success,
                height: 48
            ) {
                onNavigate()
            }
            .padding(.top, 10)

            Label(hint.text, systemImage: hint.symbolName)
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
        }
    }
}

// MARK: - الملف الطبي في المستشفى

/// بطاقة المستشفى ورقم الملف الطبي المرتبط بالموعد، مع زر نسخ الرقم لاستخدامه في الاستقبال.
private struct HospitalRecordCard: View {
    let record: HospitalRecord

    @State private var didCopy = false

    var body: some View {
        FormCard(title: "الملف الطبي", symbolName: "folder.fill.badge.person.crop", tint: JorahColor.appointment) {
            HStack(spacing: 10) {
                Image(systemName: "building.2")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(record.hospitalName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("رقم الملف: \(record.fileNumber)")
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(JorahColor.appointment)
                    if !record.notes.isEmpty {
                        Text(record.notes)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                IconButton(
                    symbolName: didCopy ? "checkmark.circle.fill" : "doc.on.doc",
                    label: didCopy ? "تم نسخ رقم الملف" : "نسخ رقم الملف",
                    tint: didCopy ? JorahColor.success : JorahColor.textSecondary
                ) {
                    UIPasteboard.general.string = record.fileNumber
                    withAnimation(.spring(duration: 0.25)) { didCopy = true }
                    Task {
                        try? await Task.sleep(for: .seconds(2))
                        withAnimation(.spring(duration: 0.25)) { didCopy = false }
                    }
                }
                .contentTransition(.symbolEffect(.replace))
            }
            .padding(.vertical, 6)
        }
    }
}

// MARK: - التعليمات والتنبيه

/// بطاقة تعليمات الطبيب وصف التنبيه المسبق القابل للتغيير.
private struct InstructionsCard: View {
    let notes: String?
    let leadTime: ReminderLeadTime
    let onChangeLeadTime: () -> Void

    var body: some View {
        FormCard(title: "التعليمات والتنبيه", symbolName: "text.badge.checkmark", tint: JorahColor.warning) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "note.text")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                Text((notes?.isEmpty == false) ? notes! : "لا توجد تعليمات لهذا الموعد")
                    .font(.body)
                    .foregroundStyle((notes?.isEmpty == false) ? JorahColor.textPrimary : JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)

            FormDivider()

            Button {
                onChangeLeadTime()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "bell.badge")
                        .font(.body)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(width: 24)
                    Text("تنبيه قبل الموعد")
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                    Spacer()
                    Text(leadTime.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.warning)
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
        }
    }
}

/// نافذة مركزية لاختيار مدة التنبيه المسبق.
private struct LeadTimePickerWindow: View {
    let selection: ReminderLeadTime
    let onSelect: (ReminderLeadTime) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "تنبيه قبل الموعد", onCancel: onDismiss)

            VStack(spacing: 8) {
                ForEach(ReminderLeadTime.allCases) { option in
                    let isSelected = option == selection
                    Button {
                        onSelect(option)
                    } label: {
                        HStack {
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(isSelected ? JorahColor.success : JorahColor.textSecondary)
                            Text(option.title)
                                .font(.body.weight(isSelected ? .semibold : .regular))
                                .foregroundStyle(JorahColor.textPrimary)
                            Spacer()
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(
                            isSelected ? AnyShapeStyle(JorahColor.success.opacity(0.12)) : AnyShapeStyle(Color.primary.opacity(0.05)),
                            in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                        )
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
    }
}

// MARK: - شريط الإجراءات السفلي

/// أربعة إجراءات بأيقونات ونص قصير في شريط زجاجي عائم.
private struct AppointmentActionBar: View {
    let shareText: String
    let onEdit: () -> Void
    let onReminder: () -> Void
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            ActionBarButton(symbolName: "pencil", title: "تعديل", tint: JorahColor.tint, action: onEdit)
            ActionBarButton(symbolName: "bell.badge.fill", title: "تنبيه", tint: JorahColor.warning, action: onReminder)
            ShareLink(item: shareText) {
                ActionBarLabel(symbolName: "square.and.arrow.up", title: "مشاركة", tint: JorahColor.success)
            }
            .buttonStyle(.pressable)
            ActionBarButton(symbolName: "trash", title: "إلغاء", tint: JorahColor.alert, action: onCancel)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .glassCard(cornerRadius: 24)
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.bottom, 8)
    }
}

private struct ActionBarButton: View {
    let symbolName: String
    let title: LocalizedStringKey
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            ActionBarLabel(symbolName: symbolName, title: title, tint: tint)
        }
        .buttonStyle(.pressable)
    }
}

private struct ActionBarLabel: View {
    let symbolName: String
    let title: LocalizedStringKey
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: symbolName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
            Text(title)
                .font(.caption2.weight(.medium))
                .foregroundStyle(JorahColor.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .contentShape(Rectangle())
    }
}

#Preview {
    let model = HomeModel(items: ReminderItem.sampleItems())
    let appointment = model.items.first { $0.type == .appointment }
    NavigationStack {
        if let appointment {
            AppointmentDetailsView(model: model, itemID: appointment.id)
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
