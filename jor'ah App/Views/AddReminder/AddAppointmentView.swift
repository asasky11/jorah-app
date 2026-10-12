import SwiftUI

/// نافذة إضافة موعد طبي (تظهر في وسط الشاشة): نوع الموعد والطبيب، الموقع، التاريخ والوقت والتنبيه المسبق.
struct AddAppointmentView: View {
    let model: HomeModel
    /// عند التعديل: الموعد الحالي الذي تُملأ منه الحقول ويُستبدل عند الحفظ.
    let existing: ReminderItem?
    let onDismiss: () -> Void

    @State private var title: String
    @State private var doctor: String
    @State private var location: String
    @State private var notes: String
    @State private var date: Date
    @State private var leadTime: ReminderLeadTime
    @State private var isShowingHelp = false

    init(model: HomeModel, existing: ReminderItem? = nil, onDismiss: @escaping () -> Void) {
        self.model = model
        self.existing = existing
        self.onDismiss = onDismiss
        _title = State(initialValue: existing?.title ?? "")
        _doctor = State(initialValue: existing?.detail ?? "")
        _location = State(initialValue: existing?.location ?? "")
        _notes = State(initialValue: existing?.notes ?? "")
        _date = State(initialValue: existing?.time ?? .now)
        _leadTime = State(initialValue: existing.map { ReminderLeadTime.matching($0.reminderLeadTime) } ?? .twoHours)
    }

    private var isEditing: Bool { existing != nil }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: isEditing ? "تعديل الموعد" : "إضافة موعد", onCancel: onDismiss, onHelp: { isShowingHelp = true })

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    FormCard(title: "معلومات الموعد", symbolName: "stethoscope", tint: JorahColor.appointment) {
                        IconTextField(symbolName: "textformat", placeholder: "نوع الموعد (مثال: مراجعة طبيب الأسنان)", text: $title)
                        FormDivider()
                        IconTextField(symbolName: "person.text.rectangle", placeholder: "اسم الطبيب والتخصص", text: $doctor)
                    }

                    FormCard(title: "الموقع", symbolName: "mappin.and.ellipse", tint: JorahColor.success) {
                        IconTextField(symbolName: "building.2", placeholder: "اسم العيادة أو المستشفى والحي", text: $location)
                    }

                    // التاريخ ثم الوقت في النصف السفلي من النافذة، كلٌّ في سطر مستقل.
                    FormCard(title: "التاريخ والوقت", symbolName: "calendar", tint: JorahColor.warning) {
                        FormRow(symbolName: "calendar", title: "التاريخ") {
                            DatePicker("التاريخ", selection: $date, in: dateRangeStart..., displayedComponents: .date)
                                .labelsHidden()
                        }
                        FormDivider()
                        FormRow(symbolName: "clock", title: "الوقت") {
                            DatePicker("الوقت", selection: $date, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                        FormDivider()
                        FormRow(symbolName: "bell.badge", title: "تنبيه قبل الموعد") {
                            Picker("تنبيه قبل الموعد", selection: $leadTime) {
                                ForEach(ReminderLeadTime.allCases) { option in
                                    Text(option.title).tag(option)
                                }
                            }
                            .labelsHidden()
                        }
                    }

                    FormCard(title: "تعليمات", symbolName: "text.badge.checkmark", tint: JorahColor.primary) {
                        IconTextField(symbolName: "note.text", placeholder: "مثال: صيام ٨ ساعات قبل الموعد", text: $notes)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: isEditing ? "حفظ التعديلات" : "حفظ الموعد", symbolName: "checkmark") { save() }
                .disabled(!canSave)
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
        }
        .alert("إرشادات سريعة", isPresented: $isShowingHelp) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("اكتب نوع الموعد واسم الطبيب، وأضف عنوان العيادة ليظهر زر الخريطة في البطاقة. التنبيه المسبق يصلك قبل الموعد بالمدة المختارة.")
        }
        .tint(JorahColor.tint)
    }

    /// عند التعديل نسمح بتاريخ الموعد الأصلي حتى لو كان في الماضي.
    private var dateRangeStart: Date {
        let today = Calendar.current.startOfDay(for: .now)
        guard let existing else { return today }
        return min(today, Calendar.current.startOfDay(for: existing.time))
    }

    private func save() {
        let trimmedLocation = location.trimmingCharacters(in: .whitespaces)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespaces)

        if var updated = existing {
            updated.title = title.trimmingCharacters(in: .whitespaces)
            updated.detail = doctor.trimmingCharacters(in: .whitespaces)
            updated.time = date
            updated.location = trimmedLocation.isEmpty ? nil : trimmedLocation
            updated.notes = trimmedNotes.isEmpty ? nil : trimmedNotes
            updated.reminderLeadTime = leadTime.interval
            model.replace(updated)
        } else {
            let item = ReminderItem(
                title: title.trimmingCharacters(in: .whitespaces),
                detail: doctor.trimmingCharacters(in: .whitespaces),
                time: date,
                type: .appointment,
                location: trimmedLocation.isEmpty ? nil : trimmedLocation,
                notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
                reminderLeadTime: leadTime.interval
            )
            model.add([item])
        }
        onDismiss()
    }
}

/// مدة التنبيه المسبق قبل الموعد.
enum ReminderLeadTime: CaseIterable, Identifiable, Equatable {
    case none
    case oneHour
    case twoHours
    case oneDay

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .none: "بدون"
        case .oneHour: "قبل ساعة"
        case .twoHours: "قبل ساعتين"
        case .oneDay: "قبل يوم"
        }
    }

    var interval: TimeInterval? {
        switch self {
        case .none: nil
        case .oneHour: 60 * 60
        case .twoHours: 2 * 60 * 60
        case .oneDay: 24 * 60 * 60
        }
    }

    /// الخيار المطابق لمدة محفوظة؛ المدد غير المعروفة تُعامل كـ«قبل ساعتين».
    static func matching(_ interval: TimeInterval?) -> ReminderLeadTime {
        guard let interval else { return .none }
        return allCases.first { $0.interval == interval } ?? .twoHours
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            AddAppointmentView(model: HomeModel(items: ReminderItem.sampleItems()), onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
