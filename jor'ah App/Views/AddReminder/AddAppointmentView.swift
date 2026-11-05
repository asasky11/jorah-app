import PhotosUI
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
    /// تظهر عند لصق نص أو صورة أو كلام لا يُعرَف كموعد.
    @State private var showsUnrecognizedPasteAlert = false
    /// خطوة اختيار طريقة الإدخال تسبق النموذج عند إضافة موعد جديد.
    @State private var phase: Phase
    @State private var photoSelection: PhotosPickerItem?
    @State private var isRecognizingImage = false
    @State private var speech = SpeechTranscriber(maxDuration: 30)

    private enum Phase { case chooseMethod, form }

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
        _phase = State(initialValue: existing == nil ? .chooseMethod : .form)
    }

    private var hospitalRecords: [HospitalRecord] { profile?.hospitalRecords ?? [] }

    private var isEditing: Bool { existing != nil }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: isEditing ? "تعديل الموعد" : "إضافة موعد", onCancel: onDismiss, onHelp: { isShowingHelp = true })

            if phase == .chooseMethod {
                methodChooser
            } else {
                formContent
            }
        }
        // عند اختيار ملف طبي والموقع فارغ أو يساوي مستشفى الملف السابق، يُملأ الموقع باسم المستشفى.
        .onChange(of: hospitalRecordID) { oldID, newID in
            let trimmed = location.trimmingCharacters(in: .whitespaces)
            let previousName = hospitalRecords.first { $0.id == oldID }?.hospitalName
            guard trimmed.isEmpty || trimmed == previousName else { return }
            location = hospitalRecords.first { $0.id == newID }?.hospitalName ?? ""
        }
        .onChange(of: photoSelection) {
            guard let photoSelection else { return }
            recognizeScreenshot(photoSelection)
        }
        .onChange(of: speech.phase) {
            if speech.phase == .done { applyText(speech.transcript, source: .voice) }
        }
        .onDisappear { speech.reset() }
        .alert("إرشادات سريعة", isPresented: $isShowingHelp) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("اكتب نوع الموعد واسم الطبيب، واختر الملف الطبي للمستشفى ليظهر رقم ملفك مع الموعد. أضف عنوان العيادة ليظهر زر الخريطة، والتنبيه المسبق يصلك قبل الموعد بالمدة المختارة.")
        }
        .alert("لم نفهم تفاصيل الموعد", isPresented: $showsUnrecognizedPasteAlert) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("تأكد أن النص أو الصورة أو الكلام يحوي تخصص الموعد أو مكانه مع يومه أو وقته، أو أدخل الموعد يدوياً.")
        }
        .tint(JorahColor.tint)
    }

    // MARK: - طرق الإدخال

    private enum InputSource { case screenshot, paste, voice }

    /// الخطوة الأولى لإضافة موعد جديد: صورة الشاشة، لصق النص، الصوت، أو الإدخال اليدوي.
    private var methodChooser: some View {
        FitOrScroll {
            VStack(spacing: JorahMetrics.cardSpacing) {
                FormCard(title: "كيف تريد إضافة الموعد؟", symbolName: "calendar.badge.plus", tint: JorahColor.appointment) {
                    Text("اختر الطريقة الأسهل لك، وسنعبّئ بيانات الموعد تلقائياً لتراجعها قبل الحفظ.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 8)

                    PhotosPicker(selection: $photoSelection, matching: .images) {
                        MethodRow(
                            symbolName: "photo.on.rectangle",
                            tint: JorahColor.appointment,
                            title: isRecognizingImage ? "جارٍ قراءة الصورة…" : "من صورة الشاشة",
                            subtitle: "ارفع لقطة شاشة لرسالة الموعد أو تطبيق «موعدي»"
                        )
                    }
                    .buttonStyle(.pressable)
                    .disabled(isRecognizingImage)

                    FormDivider()

                    // PasteButton يتجنب نافذة إذن اللصق، ويبقى مرئياً كزر النظام مع شرح فوقه.
                    HStack(spacing: 12) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(JorahColor.success, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text("لصق نص الرسالة")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                            Text("انسخ رسالة التذكير ثم اضغط لصق")
                                .font(.caption)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        Spacer(minLength: 4)
                        PasteButton(payloadType: String.self) { strings in
                            guard let text = strings.first else { return }
                            applyText(text, source: .paste)
                        }
                        .labelStyle(.iconOnly)
                        .buttonBorderShape(.capsule)
                        .tint(JorahColor.success)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)

                    FormDivider()

                    voiceRow

                    FormDivider()

                    Button {
                        withAnimation(.spring(duration: 0.3)) { phase = .form }
                    } label: {
                        MethodRow(symbolName: "square.and.pencil", tint: JorahColor.warning, title: "إدخال يدوي", subtitle: "اكتب بيانات الموعد بنفسك")
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(JorahMetrics.screenMargin)
        }
    }

    /// صف التسجيل الصوتي: بدء، إيقاف مع المؤقت، ثم التحليل.
    private var voiceRow: some View {
        Button {
            switch speech.phase {
            case .recording: speech.stop()
            case .transcribing: break
            default: speech.start()
            }
        } label: {
            switch speech.phase {
            case .recording:
                MethodRow(symbolName: "stop.fill", tint: JorahColor.alert, title: "إيقاف التسجيل (\(Int(speech.elapsed)) ث)", subtitle: "تحدث بوضوح: التخصص، المكان، اليوم والساعة")
            case .transcribing:
                MethodRow(symbolName: "waveform", tint: JorahColor.appointment, title: "جارٍ فهم كلامك…", subtitle: "لحظات ويُعبَّأ الموعد")
            case .failed(let message):
                MethodRow(symbolName: "mic.fill", tint: JorahColor.alert, title: "إعادة المحاولة بالصوت", subtitle: message)
            default:
                MethodRow(symbolName: "mic.fill", tint: JorahColor.alert, title: "بالصوت", subtitle: "مثال: «موعد عيادة الأسنان في مستشفى الملك فهد يوم الأحد الساعة ٥ مساءً»")
            }
        }
        .buttonStyle(.pressable)
        .disabled(speech.phase == .transcribing)
        .accessibilityHint("يسجّل كلامك ويحوّله إلى موعد")
    }

    /// يحلل النص المستخرج (لصق أو OCR أو كلام) ويملأ الحقول ثم ينتقل إلى النموذج للمراجعة.
    private func applyText(_ text: String, source: InputSource) {
        guard let parsed = AppointmentTextParser.parse(text) else {
            showsUnrecognizedPasteAlert = true
            return
        }
        withAnimation(.spring(duration: 0.3)) {
            title = "موعد \(parsed.specialty)"
            if let location = parsed.location { self.location = location }
            date = parsed.date
            if let url = parsed.attachedURL, notes.isEmpty {
                notes = "رابط من الرسالة: \(url.absoluteString)"
            }
            phase = .form
        }
    }

    /// يحمّل لقطة الشاشة المختارة ويستخرج نصها عبر Vision ثم يحلله.
    private func recognizeScreenshot(_ item: PhotosPickerItem) {
        isRecognizingImage = true
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            let text = if let data { await PrescriptionTextRecognizer.recognizeText(in: data) } else { String?.none }
            await MainActor.run {
                isRecognizingImage = false
                photoSelection = nil
                if let text { applyText(text, source: .screenshot) } else { showsUnrecognizedPasteAlert = true }
            }
        }
    }

    // MARK: - النموذج

    private var formContent: some View {
        VStack(spacing: 0) {
            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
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

/// صف طريقة إدخال: أيقونة ملونة، عنوان، وشرح قصير.
private struct MethodRow: View {
    let symbolName: String
    let tint: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbolName)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(tint, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.left")
                .font(.caption.weight(.bold))
                .foregroundStyle(JorahColor.textSecondary)
        }
        .frame(minHeight: JorahMetrics.minTouchTarget)
        .contentShape(Rectangle())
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
