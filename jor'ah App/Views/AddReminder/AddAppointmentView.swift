import SwiftUI

/// نافذة إضافة موعد طبي (تظهر في وسط الشاشة): نوع الموعد والطبيب، الموقع، التاريخ والوقت والتنبيه المسبق.
struct AddAppointmentView: View {
    let model: HomeModel
    /// عند التعديل: الموعد الحالي الذي تُملأ منه الحقول ويُستبدل عند الحفظ.
    let existing: ReminderItem?
    /// الملف الطبي لعرض خدمات التجمع الصحي للمريض أثناء التخطيط للموعد.
    let profile: MedicalProfile?
    let onDismiss: () -> Void

    @State private var title: String
    @State private var doctor: String
    @State private var location: String
    @State private var notes: String
    @State private var date: Date
    @State private var leadTime: ReminderLeadTime
    @State private var isShowingHelp = false
    /// الملف الطبي (المستشفى ورقم الملف) المرتبط بالموعد.
    @State private var hospitalRecordID: UUID?
    /// تظهر عند لصق نص لا يُعرَف كرسالة موعد من «موعدي».
    @State private var showsUnrecognizedPasteAlert = false

    @Environment(\.openInMaps) private var openInMaps

    init(model: HomeModel, existing: ReminderItem? = nil, profile: MedicalProfile? = nil, onDismiss: @escaping () -> Void) {
        self.model = model
        self.existing = existing
        self.profile = profile
        self.onDismiss = onDismiss
        _title = State(initialValue: existing?.title ?? "")
        _doctor = State(initialValue: existing?.detail ?? "")
        _location = State(initialValue: existing?.location ?? "")
        _notes = State(initialValue: existing?.notes ?? "")
        _date = State(initialValue: existing?.time ?? .now)
        _leadTime = State(initialValue: existing.map { ReminderLeadTime.matching($0.reminderLeadTime) } ?? .twoHours)
        _hospitalRecordID = State(initialValue: existing?.hospitalRecordID)
    }

    private var hospitalRecords: [HospitalRecord] { profile?.hospitalRecords ?? [] }

    private var isEditing: Bool { existing != nil }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: isEditing ? "تعديل الموعد" : "إضافة موعد", onCancel: onDismiss, onHelp: { isShowingHelp = true })

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    // لصق رسالة موعد من «موعدي» (وزارة الصحة) لتعبئة التخصص والموقع والتاريخ تلقائياً؛ لا تظهر عند التعديل.
                    if !isEditing {
                        FormCard(title: "رسالة موعد من موعدي", symbolName: "envelope.badge", tint: JorahColor.appointment) {
                            Text("وصلتك رسالة تذكير بموعد من وزارة الصحة؟ انسخها ثم الصقها هنا لتعبئة الحقول تلقائياً.")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, 10)

                            PasteButton(payloadType: String.self) { strings in
                                guard let text = strings.first else { return }
                                if let parsed = MOHAppointmentSMSParser.parse(text) {
                                    withAnimation(.spring(duration: 0.3)) {
                                        title = "موعد \(parsed.specialty)"
                                        if let location = parsed.location { self.location = location }
                                        date = parsed.date
                                        if let url = parsed.attachedURL, notes.isEmpty {
                                            notes = "رابط من الرسالة: \(url.absoluteString)"
                                        }
                                    }
                                } else {
                                    showsUnrecognizedPasteAlert = true
                                }
                            }
                            .buttonBorderShape(.roundedRectangle(radius: JorahMetrics.innerCornerRadius))
                            .tint(JorahColor.appointment)
                            .frame(maxWidth: .infinity)
                        }
                    }

                    FormCard(title: "معلومات الموعد", symbolName: "stethoscope", tint: JorahColor.appointment) {
                        IconTextField(symbolName: "textformat", placeholder: "نوع الموعد (مثال: مراجعة طبيب الأسنان)", text: $title)
                            .adaptiveTextDirection(for: title)
                        FormDivider()
                        IconTextField(symbolName: "person.text.rectangle", placeholder: "اسم الطبيب والتخصص", text: $doctor)
                            .adaptiveTextDirection(for: doctor)
                        FormDivider()
                        // ربط الموعد بالملف الطبي في المستشفى ليظهر رقم الملف مع الموعد.
                        HospitalRecordPickerRow(records: hospitalRecords, selectedID: $hospitalRecordID)
                    }

                    FormCard(title: "الموقع", symbolName: "mappin.and.ellipse", tint: JorahColor.success) {
                        IconTextField(symbolName: "building.2", placeholder: "اسم العيادة أو المستشفى والحي", text: $location)
                            .adaptiveTextDirection(for: location)
                        // التحقق من العنوان على الخريطة قبل الحفظ (Apple أو Google حسب الإعدادات).
                        if !location.trimmingCharacters(in: .whitespaces).isEmpty {
                            FormDivider()
                            Button {
                                openInMaps(.show(location))
                            } label: {
                                Label("معاينة الموقع على الخريطة", systemImage: "map")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.success)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .frame(minHeight: JorahMetrics.minTouchTarget)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.pressable)
                        }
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
                            .adaptiveTextDirection(for: notes)
                    }

                    // خدمات تجمع المريض الصحي: ما يتوفر من رعاية طويلة الأمد ونفسية وتأهيل، لتوجيه طلب التحويل.
                    if let profile {
                        HealthClusterServicesCard(profile: profile)
                    }
                }
                .padding(JorahMetrics.screenMargin)
            }

            PrimaryButton(title: isEditing ? "حفظ التعديلات" : "حفظ الموعد", symbolName: "checkmark") { save() }
                .disabled(!canSave)
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
        }
        // عند اختيار ملف طبي والموقع فارغ أو يساوي مستشفى الملف السابق، يُملأ الموقع باسم المستشفى.
        .onChange(of: hospitalRecordID) { oldID, newID in
            let trimmed = location.trimmingCharacters(in: .whitespaces)
            let previousName = hospitalRecords.first { $0.id == oldID }?.hospitalName
            guard trimmed.isEmpty || trimmed == previousName else { return }
            location = hospitalRecords.first { $0.id == newID }?.hospitalName ?? ""
        }
        .alert("إرشادات سريعة", isPresented: $isShowingHelp) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("اكتب نوع الموعد واسم الطبيب، واختر الملف الطبي للمستشفى ليظهر رقم ملفك مع الموعد. أضف عنوان العيادة ليظهر زر الخريطة، والتنبيه المسبق يصلك قبل الموعد بالمدة المختارة.")
        }
        .alert("لم يتم التعرّف على الرسالة", isPresented: $showsUnrecognizedPasteAlert) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("تأكد أن النص المنسوخ هو رسالة تذكير بموعد من منظومة «موعدي» التابعة لوزارة الصحة.")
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
            updated.hospitalRecordID = hospitalRecordID
            model.replace(updated)
        } else {
            let item = ReminderItem(
                title: title.trimmingCharacters(in: .whitespaces),
                detail: doctor.trimmingCharacters(in: .whitespaces),
                time: date,
                type: .appointment,
                location: trimmedLocation.isEmpty ? nil : trimmedLocation,
                notes: trimmedNotes.isEmpty ? nil : trimmedNotes,
                reminderLeadTime: leadTime.interval,
                hospitalRecordID: hospitalRecordID
            )
            model.add([item])
        }
        onDismiss()
    }
}

/// بطاقة مختصرة في نافذة الموعد: خدمات تجمع المريض الصحي المهمة لمريض الزهايمر وكبار السن.
private struct HealthClusterServicesCard: View {
    let profile: MedicalProfile

    private var isAlzheimerContext: Bool { profile.needsSimplifiedMode }

    var body: some View {
        FormCard(title: "خدمات تجمعك الصحي", symbolName: "building.2.crop.circle.fill", tint: JorahColor.appointment) {
            if let cluster = profile.healthCluster {
                Text(cluster.nameAr)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 4)
                HealthClusterServicesList(cluster: cluster, kinds: isAlzheimerContext ? FacilityKind.alzheimerRelevant : [.general, .psychiatric, .rehabilitation])
                if isAlzheimerContext, let missing = cluster.missingAlzheimerServices.first(where: { $0 != .general }) {
                    let alternatives = HealthClusterCatalog.alternatives(for: cluster, offering: missing, limit: 2)
                    if !alternatives.isEmpty {
                        Label("لا توجد \(missing.title) في تجمعك؛ أقرب بديل: \(alternatives.map(\.nameAr).joined(separator: " أو ")). اطلب التحويل عبر طبيب الأسرة.", systemImage: "arrow.triangle.branch")
                            .font(.caption)
                            .foregroundStyle(JorahColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 8)
                    }
                }
            } else {
                Text("حدد تجمعك الصحي من «ملفي الطبي» ليظهر هنا ما يتوفر فيه من رعاية طويلة الأمد ونفسية وتأهيل.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }
        }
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
