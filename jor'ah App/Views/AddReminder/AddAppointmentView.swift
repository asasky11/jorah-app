import SwiftUI
import PhotosUI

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
    /// موعد مضاف مسبقاً بالوقت نفسه والعنوان أو الموقع نفسه؛ يُنبَّه إليه بدل حفظ نسخة مكررة.
    @State private var duplicate: ReminderItem?
    /// الملف الطبي (المستشفى ورقم الملف) المرتبط بالموعد.
    @State private var hospitalRecordID: UUID?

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
                    // تعبئة التخصص والموقع والتاريخ تلقائياً من رسالة موعد (لصق نصها أو صورة شاشة لها)؛ لا تظهر عند التعديل.
                    if !isEditing {
                        AppointmentAutofillCard(onParsed: apply)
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
        .alert("هذا الموعد مضاف مسبقاً", isPresented: Binding(get: { duplicate != nil }, set: { if !$0 { duplicate = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            if let duplicate {
                Text("يوجد موعد «\(duplicate.title)» في الوقت نفسه (\(duplicate.time.formatted(.dateTime.day().month(.wide).hour().minute().locale(Locale(identifier: "ar"))))). لن يُضاف مرة أخرى.")
            }
        }
        .tint(JorahColor.tint)
    }

    /// عند التعديل نسمح بتاريخ الموعد الأصلي حتى لو كان في الماضي.
    private var dateRangeStart: Date {
        let today = Calendar.current.startOfDay(for: .now)
        guard let existing else { return today }
        return min(today, Calendar.current.startOfDay(for: existing.time))
    }

    /// يملأ الحقول من رسالة موعد معروفة؛ إن لم تذكر الرسالة وقتاً يبقى الوقت المختار حالياً كما هو.
    private func apply(_ parsed: MOHAppointmentSMSParser.ParsedAppointment) {
        withAnimation(.spring(duration: 0.3)) {
            title = "موعد \(parsed.specialty)"
            if let doctor = parsed.doctor { self.doctor = doctor }
            if let location = parsed.location { self.location = location }
            if parsed.hasTime {
                date = parsed.date
            } else {
                let calendar = Calendar.current
                let time = calendar.dateComponents([.hour, .minute], from: date)
                date = calendar.date(bySettingHour: time.hour ?? 9, minute: time.minute ?? 0, second: 0, of: parsed.date) ?? parsed.date
            }
            if let parsedNotes = parsed.notes, notes.trimmingCharacters(in: .whitespaces).isEmpty {
                notes = parsedNotes
            }
        }
    }

    private func save() {
        let trimmedLocation = location.trimmingCharacters(in: .whitespaces)
        let trimmedNotes = notes.trimmingCharacters(in: .whitespaces)
        if let match = ReminderItem.duplicateAppointment(in: model.items, title: title, location: trimmedLocation, time: date, excluding: existing?.id) {
            duplicate = match
            return
        }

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

/// بطاقة تعبئة الموعد تلقائياً: يلصق المستخدم نص رسالة الموعد (أو يكتبه)، أو يختار صورة شاشة لها
/// فيُستخرج نصها بالتعرف الضوئي (Vision)، ثم يُحلَّل بـ MOHAppointmentSMSParser وتُملأ الحقول.
private struct AppointmentAutofillCard: View {
    let onParsed: (MOHAppointmentSMSParser.ParsedAppointment) -> Void

    @State private var text = ""
    @State private var photoSelection: PhotosPickerItem?
    @State private var isRecognizingImage = false
    /// ملخص ما تمت تعبئته بعد آخر تحليل ناجح.
    @State private var filledSummary: String?
    @State private var unrecognizedMessage: String?
    /// آخر نص طُبّق، لئلا يُعاد تطبيق النص نفسه مع كل تعديل بسيط في الحقل.
    @State private var lastAppliedText = ""
    /// يُطوى النص المقروء بعد تعبئة ناجحة من لصق أو صورة، لتظهر الحقول المعبّأة مباشرة دون تمرير طويل.
    @State private var isTextCollapsed = false
    /// مصدر النص الحالي لسطر الطيّ («صورة الشاشة» أو «الرسالة الملصقة»).
    @State private var textSource = "الرسالة الملصقة"

    var body: some View {
        FormCard(title: "تعبئة تلقائية من رسالة الموعد", symbolName: "envelope.badge", tint: JorahColor.appointment) {
            Text("الصق رسالة تذكير الموعد (موعدي، صحتي، أو التجمع الصحي) أو اختر صورة شاشة لها، وستُعبّأ الحقول تلقائياً لتراجعها قبل الحفظ.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 8)

            if isTextCollapsed {
                collapsedTextRow
            } else {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("نص رسالة الموعد…")
                            .font(.body)
                            .foregroundStyle(JorahColor.textSecondary)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                    }
                    TextEditor(text: $text)
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 90)
                }
                .adaptiveTextDirection(for: text)

                // بعد تعبئة ناجحة يمكن إعادة طيّ النص الذي فُتح للمراجعة.
                if filledSummary != nil {
                    Button {
                        withAnimation(.spring(duration: 0.3)) { isTextCollapsed = true }
                    } label: {
                        Label("إخفاء النص", systemImage: "chevron.up")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(JorahColor.appointment)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)
                }
            }

            if let filledSummary {
                Label(filledSummary, systemImage: "checkmark.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(JorahColor.success)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 6)
            }

            FormDivider()

            HStack(spacing: 10) {
                Button(action: pasteFromClipboard) {
                    Label("لصق الرسالة", systemImage: "doc.on.clipboard")
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.borderedProminent)

                PhotosPicker(selection: $photoSelection, matching: .images) {
                    Label(isRecognizingImage ? "جارٍ القراءة…" : "صورة شاشة", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.bordered)
                .disabled(isRecognizingImage)
            }
            .buttonBorderShape(.roundedRectangle(radius: JorahMetrics.innerCornerRadius))
            .tint(JorahColor.appointment)
            .labelStyle(.titleAndIcon)
            .font(.subheadline.weight(.semibold))
            .padding(.top, 8)
        }
        // يُطبَّق تلقائياً بمجرد أن يصبح النص رسالة موعد معروفة (لصقاً من قائمة النظام أو كتابة)؛ اللصق في الحقل
        // (زيادة كبيرة دفعة واحدة) يطوي النص كزر اللصق، أما الكتابة حرفاً حرفاً فتبقيه مفتوحاً.
        .onChange(of: text) { oldText, newText in
            if newText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                filledSummary = nil
                isTextCollapsed = false
                return
            }
            if newText.trimmingCharacters(in: .whitespacesAndNewlines).count > 20,
               let parsed = MOHAppointmentSMSParser.parse(newText) {
                let isPaste = newText.count - oldText.count > 20
                apply(parsed, from: newText, collapsingAs: isPaste ? "الرسالة الملصقة" : nil)
            }
        }
        .onChange(of: photoSelection) { _, item in
            if let item { recognizeText(from: item) }
        }
        .alert("لم يتم التعرّف على الموعد", isPresented: Binding(get: { unrecognizedMessage != nil }, set: { if !$0 { unrecognizedMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(unrecognizedMessage ?? "")
        }
    }

    /// يقرأ الحافظة مباشرة بدل PasteButton: Transferable الخاص بـ PasteButton يعيد مصفوفة فارغة لنصوص
    /// منسوخة من تطبيق الرسائل (تحمل تنسيقاً غنياً)، فيبدو الزر وكأنه لا يفعل شيئاً بعد موافقة المستخدم.
    private func pasteFromClipboard() {
        guard let pasted = clipboardText(), !pasted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            unrecognizedMessage = "الحافظة فارغة. افتح رسالة الموعد، اضغط عليها مطولاً واختر «نسخ»، ثم عُد واضغط «لصق الرسالة»."
            return
        }
        text = pasted
        analyze(pasted, source: "الرسالة الملصقة", failure: "النص المنسوخ لا يحوي تاريخ موعد واضحاً. تأكد أنك نسخت رسالة الموعد كاملة، أو عدّل النص في الحقل.")
    }

    /// نص الحافظة بأي صيغة متاحة: نص عادي، أو نص منسّق (RTF/HTML) يُحوَّل إلى نص.
    private func clipboardText() -> String? {
        let pasteboard = UIPasteboard.general
        if let string = pasteboard.string, !string.isEmpty { return string }
        for (type, documentType) in [("public.rtf", NSAttributedString.DocumentType.rtf), ("public.html", .html)] {
            if let data = pasteboard.data(forPasteboardType: type),
               let attributed = try? NSAttributedString(data: data, options: [.documentType: documentType], documentAttributes: nil) {
                return attributed.string
            }
        }
        return pasteboard.strings?.first
    }

    private func recognizeText(from item: PhotosPickerItem) {
        isRecognizingImage = true
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            var recognized: String?
            if let data {
                recognized = await PrescriptionTextRecognizer.recognizeText(in: data)
            }
            await MainActor.run {
                isRecognizingImage = false
                photoSelection = nil
                guard let recognized else {
                    unrecognizedMessage = "لم نتمكن من قراءة نص في الصورة. جرّب صورة شاشة أوضح لرسالة الموعد."
                    return
                }
                text = recognized
                analyze(recognized, source: "صورة الشاشة", failure: "قرأنا نص الصورة لكن لم نجد فيه تاريخ موعد واضحاً. راجع النص في الحقل وعدّله إن لزم.")
            }
        }
    }

    private func analyze(_ value: String, source: String, failure: String) {
        if let parsed = MOHAppointmentSMSParser.parse(value) {
            apply(parsed, from: value, collapsingAs: source)
        } else {
            filledSummary = nil
            // يبقى النص مفتوحاً ليراجعه المستخدم ويعدّله.
            isTextCollapsed = false
            unrecognizedMessage = failure
        }
    }

    /// يملأ الحقول؛ مع `source` (لصق أو صورة) يُطوى النص ويُذكر مصدره في سطر الطيّ.
    private func apply(_ parsed: MOHAppointmentSMSParser.ParsedAppointment, from value: String, collapsingAs source: String? = nil) {
        guard value != lastAppliedText else { return }
        lastAppliedText = value
        onParsed(parsed)
        if let source {
            textSource = source
            withAnimation(.spring(duration: 0.3)) { isTextCollapsed = true }
        }

        var filled: [String] = []
        if parsed.specialty != MOHAppointmentSMSParser.fallbackSpecialty { filled.append("التخصص") }
        if parsed.doctor != nil { filled.append("الطبيب") }
        if parsed.location != nil { filled.append("الموقع") }
        filled.append(parsed.hasTime ? "التاريخ والوقت" : "التاريخ")
        if parsed.notes != nil { filled.append("الملاحظات") }
        var summary = "تمت تعبئة: " + filled.joined(separator: "، ")
        if !parsed.hasTime { summary += ". لم تذكر الرسالة وقتاً، اضبطه يدوياً." }
        filledSummary = summary
    }

    /// سطر مختصر مكان النص المطوي: مصدره، وزر «عرض النص» لفتحه ومراجعته أو تعديله.
    private var collapsedTextRow: some View {
        Button {
            withAnimation(.spring(duration: 0.3)) { isTextCollapsed = false }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: textSource == "صورة الشاشة" ? "text.viewfinder" : "doc.plaintext")
                    .foregroundStyle(JorahColor.appointment)
                Text("نص \(textSource)")
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Label("عرض النص", systemImage: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(JorahColor.appointment)
                    .labelStyle(.titleAndIcon)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityHint("يعرض النص المقروء لمراجعته أو تعديله")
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
