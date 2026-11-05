import PhotosUI
import SwiftUI

/// اسم دواء ينتظر فتح نموذج الإضافة (من كتالوج الأدوية). يُقرأ مرة واحدة عند إنشاء النموذج ثم يُمسح،
/// فلا يعتمد على التقاط حالة الجذر داخل إغلاق النافذة الوسطية.
@MainActor
enum PendingMedicationName {
    static var value = ""

    static func take() -> String {
        defer { value = "" }
        return value
    }
}

/// شاشة جدولة الدواء بمسار تفاعلي من ٥ خطوات (ملف التعليمات ٢.٠)، تظهر خطوة واحدة في كل مرة:
/// ١ هوية الدواء، ٢ الشكل الصيدلاني وسعة العبوة، ٣ عدد المرات، ٤ أول جرعة ومدة العلاج، ٥ التقييم الذكي والاعتماد.
struct AddMedicationView: View {
    let model: HomeModel
    /// سياق المريض (الروتين، الأمراض، الوضع المبسّط) لمحرك الجدولة الذكية.
    var profile: MedicalProfile? = nil
    var caregiverName: String = "شريك الرعاية"
    var caregiverPhone: String = ""
    /// اسم يُملأ مسبقاً (من كتالوج الأدوية)؛ فارغ للإضافة العادية.
    var initialName: String = ""
    let onDismiss: () -> Void

    init(model: HomeModel, profile: MedicalProfile? = nil, caregiverName: String = "شريك الرعاية", caregiverPhone: String = "", initialName: String = "", onDismiss: @escaping () -> Void) {
        self.model = model
        self.profile = profile
        self.caregiverName = caregiverName
        self.caregiverPhone = caregiverPhone
        self.initialName = initialName
        self.onDismiss = onDismiss
        // الاسم المُختار من كتالوج الأدوية يُملأ منذ الإنشاء فيظهر في الخطوة الأولى دون انتظار ظهور الواجهة.
        let pending = PendingMedicationName.take()
        _name = State(initialValue: initialName.isEmpty ? pending : initialName)
    }

    @Environment(\.openURL) private var openURL

    // الخطوة ١: الهوية
    @State private var name = ""
    @State private var strength = ""
    @State private var catalogVersion = 0
    @State private var transcriber = SpeechTranscriber(maxDuration: 8)
    @State private var photoSelection: PhotosPickerItem?
    @State private var isShowingCamera = false
    @State private var isRecognizingPhoto = false
    /// نتيجة آخر قراءة من الصورة: من الكتالوج، أو أُضيف من مصدر رسمي، أو نص خام يحتاج تحققاً.
    @State private var photoStatus: String?
    // الخطوة ٢: الشكل والعبوة
    @State private var form: DosageForm = .tablet
    @State private var doseAmount: Double = 1
    @State private var dropSite: DropSite = .bothEyes
    @State private var packageSize = 30
    /// المتبقي فعلاً الآن (قد يكون المستخدم تناول جزءاً من العبوة قبل البدء بالتطبيق).
    @State private var remainingNow = 30
    @State private var hasUsedSome = false

    @State private var pillShape: PillShape = .round
    @State private var pillColor: PillColor = .white
    // الخطوة ٣: المرات
    @State private var dosesPerDay = 1
    // الخطوة ٤: أول جرعة والمدة
    @State private var firstDoseTime = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: .now) ?? .now
    @State private var doseTimes: [Date] = []
    @State private var hasManualTimes = false
    @State private var isOngoing = true
    @State private var durationDays = 7
    @State private var instruction: IntakeInstruction = .none
    @State private var repeatOption: RepeatOption = .daily
    @State private var selectedWeekdays: Set<Int> = []
    // الخطوة ٥: الاعتماد
    @State private var isCritical = false
    @State private var notificationsEnabled = true
    @State private var isShowingFreeze = false
    @State private var freezeMessage: String?
    @State private var isShowingHelp = false

    @State private var step = 1
    private let totalSteps = 5

    // MARK: - المشتقات

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }
    private var fullName: String {
        let trimmedStrength = strength.trimmingCharacters(in: .whitespaces)
        return trimmedStrength.isEmpty || trimmedName.contains(trimmedStrength) ? trimmedName : "\(trimmedName) \(trimmedStrength)"
    }
    private var nameMatches: [DrugMatch] {
        _ = catalogVersion
        guard trimmedName.count >= 2 else { return [] }
        return DrugCatalog.matches(for: trimmedName, limit: 4)
    }
    private var isRecognized: Bool { nameMatches.contains { $0.isConfident } }
    private var existingMedications: [ScheduleAdvisor.ExistingMedication] {
        model.medicationOverviews().map { ScheduleAdvisor.ExistingMedication(name: $0.info.name, dailyMinutes: $0.dailyTimes.map { DailyRoutine.minutes(of: $0) }) }
    }
    private var analysis: ScheduleAnalysis? {
        _ = catalogVersion
        guard trimmedName.count >= 2 else { return nil }
        return ScheduleAdvisor.analyze(name: trimmedName, instruction: instruction, dosesPerDay: dosesPerDay, profile: profile, existing: existingMedications)
    }
    private var isAntibiotic: Bool { _ = catalogVersion; return ScheduleAdvisor.isAntibiotic(trimmedName) }
    private var routine: DailyRoutine { profile?.routine ?? .standard }
    private var doseMinutes: [Int] { doseTimes.map { DailyRoutine.minutes(of: $0) } }
    private var spacingIssue: (message: String, suggested: [SuggestedDoseTime])? { ScheduleAdvisor.spacingIssue(name: trimmedName, minutes: doseMinutes) }
    private var inventory: InventoryStatus {
        InventoryStatus.compute(form: form, initialStock: effectiveStock, doseAmount: doseAmount, dosesPerDay: dosesPerDay, durationDays: isOngoing ? nil : durationDays)
    }
    /// المخزون الفعلي الذي تُبنى عليه الجدولة: المتبقي الآن إن استُهلك جزء، وإلا العبوة كاملة.
    private var effectiveStock: Int { hasUsedSome ? min(remainingNow, packageSize) : packageSize }
    /// عدد الجرعات التي تغطيها العبوة فعلاً.
    private var dosesCoveredByStock: Int? {
        form.tracksQuantity ? Int((Double(effectiveStock) / max(0.25, doseAmount)).rounded(.down)) : nil
    }
    /// عدد الجرعات التي ستُجدول الآن: المدة (أو أسبوعان) بحدّ ما يغطيه المخزون.
    private var scheduledDoseCount: Int {
        let days = isOngoing ? MedicationSchedule.horizonDays : durationDays
        let planned = days * dosesPerDay
        return dosesCoveredByStock.map { min($0, planned) } ?? planned
    }

    private var rule: RepeatRule { repeatOption.rule(weekdays: selectedWeekdays) }
    private var courseEndDate: Date? {
        isOngoing ? nil : Calendar.current.date(byAdding: .day, value: durationDays - 1, to: Calendar.current.startOfDay(for: .now))
    }

    private var canAdvance: Bool {
        switch step {
        case 1: return !trimmedName.isEmpty
        case 2: return packageSize > 0 && doseAmount > 0 && (!hasUsedSome || remainingNow <= packageSize)
        case 3: return dosesPerDay >= 1
        case 4: return !doseTimes.isEmpty && (repeatOption != .weekdays || !selectedWeekdays.isEmpty) && (isOngoing || durationDays >= 1)
        default: return analysis?.duplicate == nil
        }
    }

    private var stepTitle: String {
        switch step {
        case 1: "١ · هوية الدواء"
        case 2: "٢ · الشكل الصيدلاني والعبوة"
        case 3: "٣ · عدد المرات في اليوم"
        case 4: "٤ · أول جرعة ومدة العلاج"
        default: "٥ · التقييم والاعتماد"
        }
    }

    /// مسافة أوسع بين عناصر كل بطاقة حتى لا تتزاحم الخيارات والملاحظات.
    static let cardContentSpacing: CGFloat = 12
    /// الحد الأعلى لارتفاع النافذة؛ على الشاشات الأصغر تأخذ ما يتاح لها.
    static let windowMaxHeight: CGFloat = 720

    var body: some View {
        VStack(spacing: 0) {
            ModalHeader(title: "جدولة دواء", onCancel: onDismiss, onHelp: { isShowingHelp = true })

            StepProgress(current: step, total: totalSteps, title: stepTitle)
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, 8)

            FitOrScroll {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    switch step {
                    case 1: identityStep
                    case 2: formStep
                    case 3: frequencyStep
                    case 4: timingStep
                    default: reviewStep
                    }
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, JorahMetrics.screenMargin)
                .id(step)
                .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .move(edge: .trailing).combined(with: .opacity)))
            }
            // ارتفاع ثابت للنافذة: المحتوى يبدأ من الأعلى ويتمرر عند الحاجة، فلا تكبر النافذة
            // أو تصغر مع كل خيار (مثل «بدأت الدواء قبل التطبيق» أو «مدة محددة»).
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .animation(.spring(duration: 0.35), value: step)

            HStack(spacing: 10) {
                if step > 1 {
                    Button {
                        withAnimation(.spring(duration: 0.3)) { step -= 1 }
                    } label: {
                        Label("السابق", systemImage: "chevron.forward")
                            .font(.headline)
                            .foregroundStyle(JorahColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }
                PrimaryButton(title: step == totalSteps ? "اعتماد الجدول وحفظ الدواء" : "التالي", symbolName: step == totalSteps ? "checkmark" : "chevron.backward", tint: step == totalSteps ? JorahColor.success : JorahColor.primary) {
                    advance()
                }
                .disabled(!canAdvance)
            }
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.bottom, JorahMetrics.screenMargin)
        }
        .frame(maxHeight: Self.windowMaxHeight)
        .alert("إرشادات سريعة", isPresented: $isShowingHelp) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text("خمس خطوات قصيرة: اكتب اسم الدواء أو صوّره أو أملِه بصوتك، اختر شكله وسعة عبوته، حدد عدد المرات كما قال الطبيب، ثم وقت أول جرعة ومدة العلاج، وأخيراً راجع التقييم الذكي واعتمد.")
        }
        .alert("تجميد الجدولة: تعارض حرج", isPresented: $isShowingFreeze) {
            if !caregiverPhone.isEmpty {
                Button("إبلاغ \(caregiverName) الآن") { notifyCaregiverAboutConflict() }
            }
            Button("حفظ بموافقة الطبيب", role: .destructive) { performSave() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text(freezeMessage ?? "")
        }
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraCaptureView { image in
                if let data = CameraCaptureView.compressed(image, maxSize: 1600) { recognizePhoto(data) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: photoSelection) {
            guard let photoSelection else { return }
            Task {
                if let data = await ProfileImageLoader.thumbnailData(from: photoSelection, maxSize: 1600) { recognizePhoto(data) }
            }
        }
        .onChange(of: transcriber.phase) { _, phase in
            if phase == .done, !transcriber.transcript.isEmpty {
                withAnimation(.spring(duration: 0.3)) { name = transcriber.transcript }
            }
        }
        .onDisappear { transcriber.reset() }
        .tint(JorahColor.tint)
    }

    // MARK: - الخطوة ١: الهوية

    private var identityStep: some View {
        FormCard(title: "ما اسم الدواء؟", symbolName: "pills.fill", tint: JorahColor.success, contentSpacing: AddMedicationView.cardContentSpacing) {
            Text("اكتب الاسم التجاري كما على العبوة، أو صوّر العبوة، أو أملِه بصوتك. سنتعرف على المادة الفعالة والفئة تلقائياً.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                IconTextField(symbolName: "textformat", placeholder: "مثال: أوجمنتين ٦٢٥", text: $name)
                    .adaptiveTextDirection(for: name)
                Button {
                    if transcriber.isRecording { transcriber.stop() } else { transcriber.start() }
                } label: {
                    Image(systemName: transcriber.isRecording ? "stop.fill" : "mic.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(transcriber.isRecording ? JorahColor.alert : JorahColor.success, in: Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(transcriber.isRecording ? "إيقاف الإملاء" : "إملاء اسم الدواء")
            }
            HStack(spacing: 8) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    SmallAction(title: "تصوير العبوة", symbolName: "camera.fill") { isShowingCamera = true }
                }
                PhotosPicker(selection: $photoSelection, matching: .images) {
                    SmallActionLabel(title: "من الصور", symbolName: "photo.on.rectangle")
                }
                .buttonStyle(.pressable)
            }
            if isRecognizingPhoto {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("جارٍ قراءة اسم الدواء من الصورة والتحقق منه…")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .frame(minHeight: 32)
            } else if let photoStatus {
                Label(photoStatus, systemImage: "text.viewfinder")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            DrugRecognitionRow(name: name, matches: nameMatches) { match in
                withAnimation(.spring(duration: 0.3)) {
                    name = match.matchedBrand
                    if strength.isEmpty, let detected = DrugCatalog.normalize(name).strength { strength = detected }
                }
            }
            if !isRecognized, trimmedName.count >= 3 {
                DrugLookupRow(name: trimmedName) {
                    withAnimation(.spring(duration: 0.3)) { catalogVersion += 1 }
                }
            }
            FormDivider()
            IconTextField(symbolName: "scalemass", placeholder: "التركيز (مثال: ٥٠٠ ملغ) — اختياري", text: $strength)
                .adaptiveTextDirection(for: strength)
            if let entry = analysis?.drug.entry {
                FormDivider()
                FormRow(symbolName: "atom", title: "المادة الفعالة") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(analysis?.drug.displayIngredient ?? entry.ingredient)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(entry.drugClass.title)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                }
                if isAntibiotic {
                    Label(ScheduleAdvisor.antibioticReminder, systemImage: "exclamationmark.shield.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(JorahColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }
            }
        }
    }

    // MARK: - الخطوة ٢: الشكل والعبوة

    private var formStep: some View {
        VStack(spacing: JorahMetrics.cardSpacing) {
            FormCard(title: "ما شكل الدواء؟", symbolName: form.symbolName, tint: JorahColor.appointment, contentSpacing: AddMedicationView.cardContentSpacing) {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(DosageForm.allCases) { option in
                        let isSelected = option == form
                        Button {
                            withAnimation(.spring(duration: 0.25)) {
                                form = option
                                doseAmount = option.defaultDoseAmount
                                packageSize = option.defaultPackageSize
                                remainingNow = option.defaultPackageSize
                                hasUsedSome = false

                            }
                        } label: {
                            VStack(spacing: 6) {
                                Image(systemName: option.symbolName)
                                    .font(.title3)
                                Text(option.title)
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.8)
                                    .multilineTextAlignment(.center)
                            }
                            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 70)
                            .background(isSelected ? AnyShapeStyle(JorahColor.appointment) : AnyShapeStyle(Color.primary.opacity(0.06)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.pressable)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
                Label(form.usageGuidance, systemImage: "lightbulb.fill")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            FormCard(title: "مقدار الجرعة الواحدة", symbolName: "number.circle", tint: JorahColor.warning, contentSpacing: AddMedicationView.cardContentSpacing) {
                HStack(spacing: 8) {
                    ForEach(form.doseAmountOptions, id: \.self) { option in
                        let isSelected = option == doseAmount
                        Button {
                            doseAmount = option
                        } label: {
                            Text(form.doseText(amount: option))
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(isSelected ? AnyShapeStyle(JorahColor.warning) : AnyShapeStyle(Color.primary.opacity(0.06)), in: Capsule())
                        }
                        .buttonStyle(.pressable)
                    }
                }
                if form == .drops {
                    FormDivider()
                    FormRow(symbolName: "eye", title: "موضع القطرة") {
                        Picker("موضع القطرة", selection: $dropSite) {
                            ForEach(DropSite.allCases) { Text($0.title).tag($0) }
                        }
                        .labelsHidden()
                    }
                }
                if form == .tablet {
                    FormDivider()
                    PillPicker(shape: $pillShape, color: $pillColor)
                }
            }

            FormCard(title: "سعة العبوة", symbolName: "shippingbox.fill", tint: JorahColor.success, contentSpacing: AddMedicationView.cardContentSpacing) {
                Stepper(value: $packageSize, in: 1...1000, step: form == .syrup ? 10 : 1) {
                    HStack(spacing: 10) {
                        Image(systemName: "cube.box")
                            .foregroundStyle(JorahColor.textSecondary)
                            .frame(width: 24)
                        Text(form.packageLabel)
                            .font(.subheadline)
                            .foregroundStyle(JorahColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Text("\(packageSize) \(form.packageUnit)")
                            .font(.body.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(JorahColor.success)
                    }
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .onChange(of: packageSize) { if !hasUsedSome || remainingNow > packageSize { remainingNow = packageSize } }
                if form.tracksQuantity {
                    FormDivider()
                    Toggle(isOn: $hasUsedSome) {
                        Label("بدأت الدواء قبل التطبيق؟ (استُهلك جزء من العبوة)", systemImage: "minus.circle")
                            .font(.subheadline)
                            .foregroundStyle(JorahColor.textPrimary)
                    }
                    .tint(JorahColor.warning)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .onChange(of: hasUsedSome) { if !hasUsedSome { remainingNow = packageSize } }
                    if hasUsedSome {
                        Stepper(value: $remainingNow, in: 0...packageSize, step: form == .syrup ? 5 : 1) {
                            HStack(spacing: 10) {
                                Image(systemName: "number")
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .frame(width: 24)
                                Text("المتبقي الآن فعلاً")
                                    .font(.subheadline)
                                    .foregroundStyle(JorahColor.textPrimary)
                                Spacer()
                                Text("\(remainingNow) \(form.packageUnit)")
                                    .font(.body.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(remainingNow == 0 ? JorahColor.alert : JorahColor.warning)
                            }
                        }
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        Text("مثال: شريط فيه ١٠ حبات تناولت منه ٤ قبل البدء، فالمتبقي ٦. الجدول والتنبيهات تُبنى على المتبقي لا على سعة العبوة.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                if let days = form.expiryAfterOpeningDays {

                    Label("تُتلف العبوة بعد \(days) يوماً من فتحها حتى لو تبقى فيها سائل؛ سنذكّرك بذلك.", systemImage: "calendar.badge.exclamationmark")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6)
                }
            }
        }
    }

    // MARK: - الخطوة ٣: المرات

    private var frequencyStep: some View {
        FormCard(title: "كم مرة في اليوم حدد الطبيب؟", symbolName: "clock.fill", tint: JorahColor.warning, contentSpacing: AddMedicationView.cardContentSpacing) {
            TimesPerDayPicker(count: dosesPerDay) { count in
                withAnimation(.spring(duration: 0.3)) {
                    dosesPerDay = count
                    hasManualTimes = false
                }
            }
            FormDivider()
            FormRow(symbolName: "timer", title: "الفاصل بين الجرعات") {
                Text("كل \(ScheduleAdvisor.intervalHours(dosesPerDay: dosesPerDay)) ساعات")
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.warning)
            }
            FormDivider()
            FormRow(symbolName: "fork.knife", title: "طريقة التناول") {
                Picker("طريقة التناول", selection: $instruction) {
                    ForEach(IntakeInstruction.allCases) { option in Text(option.title).tag(option) }
                }
                .labelsHidden()
            }
            if let recommended = ScheduleAdvisor.recommendedInstruction(for: trimmedName), recommended != instruction {
                Button {
                    withAnimation(.spring(duration: 0.25)) { instruction = recommended }
                } label: {
                    Label("الموصى به لهذا الدواء: \(recommended.title)", systemImage: "wand.and.stars")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: 32)
                }
                .buttonStyle(.pressable)
            }
            Text(isAntibiotic
                 ? "مضاد حيوي: ستُوزَّع الجرعات بتباعد متساوٍ تماماً على مدار ٢٤ ساعة."
                 : "سنربط الجرعات بوجباتك ونومك حسب روتينك في الملف الطبي.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }

    // MARK: - الخطوة ٤: أول جرعة والمدة

    private var timingStep: some View {
        VStack(spacing: JorahMetrics.cardSpacing) {
            FormCard(title: "متى أول جرعة في اليوم؟", symbolName: "sunrise.fill", tint: JorahColor.warning, contentSpacing: AddMedicationView.cardContentSpacing) {
                DatePicker("أول جرعة", selection: $firstDoseTime, displayedComponents: .hourAndMinute)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                    .onChange(of: firstDoseTime) { rebuildTimes(force: true) }
                FormDivider()
                DoseTimesList(times: $doseTimes, drugName: trimmedName, routine: routine) { hasManualTimes = true }
                if let issue = spacingIssue {
                    Label(issue.message, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(JorahColor.alert)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        withAnimation(.spring(duration: 0.3)) {
                            hasManualTimes = false
                            doseTimes = issue.suggested.map { $0.date() }
                        }
                    } label: {
                        Label("اعتماد التباعد الصحيح: " + issue.suggested.map { $0.date().formatted(date: .omitted, time: .shortened) }.joined(separator: "، "), systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.alert)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: JorahMetrics.minTouchTarget)
                            .background(JorahColor.alert.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                } else if hasManualTimes {
                    SuggestionStatusRow(isUsingSuggested: false, hasManualTimes: true) { rebuildTimes(force: true) }
                } else {
                    Label("الأوقات مبنية تلقائياً من أول جرعة وعدد المرات" + (isAntibiotic ? " بتباعد متساوٍ" : " وربطها بالوجبات"), systemImage: "sparkles")
                        .font(.caption)
                        .foregroundStyle(JorahColor.success)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 32)
                }
            }
            .onAppear { rebuildTimes(force: false) }

            FormCard(title: "مدة العلاج", symbolName: "calendar.badge.clock", tint: JorahColor.appointment, contentSpacing: AddMedicationView.cardContentSpacing) {
                Picker("المدة", selection: $isOngoing) {
                    Text("مدة محددة").tag(false)
                    Text("دائم / مزمن").tag(true)
                }
                .pickerStyle(.segmented)
                .padding(.vertical, 6)
                if !isOngoing {
                    HStack(spacing: 8) {
                        ForEach([3, 5, 7, 10, 14, 30], id: \.self) { days in
                            let isSelected = days == durationDays
                            Button {
                                durationDays = days
                            } label: {
                                Text("\(days)")
                                    .font(.subheadline.weight(.bold))
                                    .monospacedDigit()
                                    .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(isSelected ? AnyShapeStyle(JorahColor.appointment) : AnyShapeStyle(Color.primary.opacity(0.06)), in: Capsule())
                            }
                            .buttonStyle(.pressable)
                            .accessibilityLabel("\(days) أيام")
                        }
                    }
                    Stepper(value: $durationDays, in: 1...365) {
                        Text("\(durationDays) يوماً · ينتهي \(courseEndDate?.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar"))) ?? "")")
                            .font(.subheadline)
                            .foregroundStyle(JorahColor.textPrimary)
                    }
                    .frame(minHeight: JorahMetrics.minTouchTarget)
                } else {
                    Picker("التكرار", selection: $repeatOption) {
                        ForEach(RepeatOption.allCases.filter { $0 != .once }) { option in Text(option.title).tag(option) }
                    }
                    .pickerStyle(.segmented)
                    if repeatOption == .weekdays {
                        WeekdayChips(selection: $selectedWeekdays)
                            .padding(.top, 8)
                    }
                }
            }
            .animation(.spring(duration: 0.3), value: isOngoing)
            .animation(.spring(duration: 0.3), value: repeatOption)
        }
    }

    // MARK: - الخطوة ٥: التقييم والاعتماد

    private var reviewStep: some View {
        VStack(spacing: JorahMetrics.cardSpacing) {
            if let duplicate = analysis?.duplicate {
                DuplicateAlertCard(
                    duplicate: duplicate,
                    newDrugName: fullName,
                    caregiverName: caregiverPhone.isEmpty ? nil : caregiverName,
                    onReplace: { model.removeMedication(named: duplicate.existingName); save() },
                    onKeepExisting: onDismiss,
                    onKeepBoth: { keepBothAfterConsultation(duplicate) },
                    onAskCaregiver: { notifyCaregiverAboutDuplicate(duplicate) }
                )
            }

            FormCard(title: "ملخص الجدول", symbolName: "checklist", tint: JorahColor.success, contentSpacing: AddMedicationView.cardContentSpacing) {
                SummaryRow(symbolName: "pills.fill", title: "الدواء", value: fullName + (analysis?.drug.entry.map { " · \($0.ingredient)" } ?? ""))
                FormDivider()
                SummaryRow(symbolName: form.symbolName, title: "الجرعة", value: form.doseText(amount: doseAmount, site: form == .drops ? dropSite : nil))
                FormDivider()
                SummaryRow(symbolName: "clock", title: "الأوقات", value: doseTimes.sorted().map { $0.formatted(date: .omitted, time: .shortened) }.joined(separator: "، ") + " (كل \(ScheduleAdvisor.intervalHours(dosesPerDay: dosesPerDay)) س)")
                FormDivider()
                SummaryRow(symbolName: "fork.knife", title: "علاقة الدواء بالوجبات", value: instruction == .none ? "بدون قيد" : instruction.title)
                FormDivider()
                SummaryRow(symbolName: "calendar", title: "المدة", value: isOngoing ? "دائم (\(rule == .daily ? "يومياً" : "أيام محددة"))" : "\(durationDays) يوماً · ينتهي \(courseEndDate?.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar"))) ?? "")")
                FormDivider()
                Label(DrugCatalog.patientTip(for: trimmedName, instruction: instruction) + " " + form.usageGuidance, systemImage: "lightbulb.fill")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                if isAntibiotic {
                    Label(ScheduleAdvisor.antibioticReminder, systemImage: "exclamationmark.shield.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(JorahColor.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            FormCard(title: "تغطية المخزون", symbolName: inventory.isSufficient ? "checkmark.seal.fill" : "exclamationmark.triangle.fill", tint: inventory.isSufficient ? JorahColor.success : JorahColor.warning, contentSpacing: AddMedicationView.cardContentSpacing) {
                Text(inventory.message)
                    .font(.subheadline)
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                if let covered = dosesCoveredByStock {
                    FormDivider()
                    if hasUsedSome {
                        SummaryRow(symbolName: "shippingbox", title: "المتبقي الآن من العبوة", value: "\(effectiveStock) من \(packageSize) \(form.packageUnit)")
                    }
                    SummaryRow(symbolName: "number.square", title: "الجرعات التي يغطيها المتبقي", value: "\(covered) جرعة")

                    SummaryRow(symbolName: "calendar.badge.checkmark", title: "ستُجدول الآن", value: "\(scheduledDoseCount) جرعة")
                    Text("لن تُجدول جرعات بلا دواء يغطيها. سنذكّرك قبل النفاد بيومين (أو عند بقاء ٣ جرعات) لإعادة الصرف، وبعد التعبئة يستكمل الجدول تلقائياً.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
                }

                if let discard = inventory.discardDate {
                    Label("تُتلف العبوة \(discard.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar")))) (٢٨ يوماً من الفتح).", systemImage: "calendar.badge.exclamationmark")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.warning)
                        .padding(.top, 4)
                }
            }

            if let analysis {
                SmartScheduleCard(analysis: analysis, isApplied: Set(doseMinutes) == Set(analysis.suggestedTimes.map(\.minutes))) {
                    withAnimation(.spring(duration: 0.3)) {
                        hasManualTimes = false
                        doseTimes = analysis.suggestedTimes.map { $0.date() }
                    }
                }
            }

            FormCard(title: "التنبيهات والأهمية", symbolName: "bell.badge.fill", tint: JorahColor.alert, contentSpacing: AddMedicationView.cardContentSpacing) {
                Toggle(isOn: $notificationsEnabled) {
                    Label("تفعيل تنبيهات الجرعات", systemImage: "bell.fill")
                        .foregroundStyle(JorahColor.textPrimary)
                }
                .tint(JorahColor.success)
                .frame(minHeight: JorahMetrics.minTouchTarget)
                FormDivider()
                Toggle(isOn: $isCritical) {
                    Label("دواء حرج (قلب، أنسولين…)", systemImage: "heart.text.square")
                        .foregroundStyle(JorahColor.textPrimary)
                }
                .tint(JorahColor.alert)
                .frame(minHeight: JorahMetrics.minTouchTarget)
            }
        }
    }

    // MARK: - الإجراءات

    private func advance() {
        if step < totalSteps {
            if step == 2, instruction == .none, let recommended = ScheduleAdvisor.recommendedInstruction(for: trimmedName) {
                instruction = recommended
            }
            if step == 3 { rebuildTimes(force: !hasManualTimes) }
            withAnimation(.spring(duration: 0.3)) { step += 1 }
        } else {
            save()
        }
    }

    /// يبني بقية أوقات اليوم من أول جرعة: تباعد متساوٍ للمضادات الحيوية، وربط بالوجبات لغيرها.
    private func rebuildTimes(force: Bool) {
        guard force || doseTimes.count != dosesPerDay else { return }
        guard AgentSupervisor.shared.policy.autoApplySuggestedTimes || doseTimes.isEmpty || force else { return }
        let first = DailyRoutine.minutes(of: firstDoseTime)
        let suggested = ScheduleAdvisor.timesFromFirstDose(name: trimmedName, firstMinutes: first, count: dosesPerDay, instruction: instruction, routine: routine, profile: profile, existing: existingMedications)
        withAnimation(.spring(duration: 0.3)) {
            hasManualTimes = false
            doseTimes = suggested.map { $0.date() }
        }
    }

    /// يقرأ اسم الدواء من صورة العبوة: أول سطر يطابق الكتالوج يُعتمد؛ وإلا يُسأل وكيل التعرف (الهيئة، موقع رونزاك، RxNorm)
    /// عن أسطر العبوة، فإن وُجد الدواء في مصدر رسمي أُضيف إلى الكتالوج واعتُمد اسمه المسجل، وإلا بقي النص الخام للمراجعة.
    private func recognizePhoto(_ data: Data) {
        isRecognizingPhoto = true
        photoStatus = nil
        Task {
            let text = await PrescriptionTextRecognizer.recognizeText(in: data) ?? ""
            let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count >= 3 }
            let matched = lines.first { DrugCatalog.matches(for: $0, limit: 1).contains { $0.isConfident } }
            guard let candidate = matched ?? lines.first else {
                isRecognizingPhoto = false
                photoStatus = "لم أتمكن من قراءة اسم الدواء من الصورة. قرّب الكاميرا من الاسم على العبوة وحاول مجدداً."
                return
            }
            let detectedStrength = DrugCatalog.normalize(candidate).strength ?? lines.lazy.compactMap { DrugCatalog.normalize($0).strength }.first
            if let match = DrugCatalog.matches(for: candidate, limit: 1).first(where: { $0.isConfident }) {
                isRecognizingPhoto = false
                withAnimation(.spring(duration: 0.3)) {
                    name = match.matchedBrand
                    if let detectedStrength { strength = detectedStrength }
                }
                photoStatus = "تعرّفت على «\(match.matchedBrand)» من الكتالوج."
                return
            }
            // ليس في الكتالوج: تُجرَّب أسطر العبوة (حتى ثلاثة تحوي حروفاً) على المصادر الرسمية.
            let candidates = ([candidate] + lines.filter { $0 != candidate && $0.unicodeScalars.contains { CharacterSet.letters.contains($0) } }).prefix(4)
            for line in candidates {
                guard let result = try? await DrugLookupService.lookup(line), result.source.isOfficial else { continue }
                let entry = DrugLookupService.learn(result)
                AgentSupervisor.shared.log(.drugLookup, "تعرف من الصورة: \(line)", outcome: .accepted, detail: "\(entry.latinIngredient) · \(result.source.title)", value: Double(result.confidence))
                isRecognizingPhoto = false
                withAnimation(.spring(duration: 0.3)) {
                    name = result.arabicBrand ?? entry.brands.first ?? result.brandName
                    if let detectedStrength { strength = detectedStrength }
                }
                photoStatus = "تعرّفت على «\(name)» وأضفته إلى الكتالوج من \(result.source.title)."
                return
            }
            isRecognizingPhoto = false
            withAnimation(.spring(duration: 0.3)) {
                name = candidate
                if let detectedStrength { strength = detectedStrength }
            }
            AgentSupervisor.shared.log(.drugLookup, "تعرف من الصورة: \(candidate)", outcome: .failed, detail: "لم يوجد في المصادر الرسمية")
            photoStatus = "قرأت «\(candidate)» ولم أجده في المصادر الرسمية؛ تحقق من مطابقته لما على العبوة."
        }
    }

    private func save() {
        if let analysis, analysis.verdict == .frozen {
            let issues = analysis.criticalIssues.map { "• مع \($0.otherName): \($0.note)" }.joined(separator: "\n")
            freezeMessage = "لا يمكن جدولة \(fullName) تلقائياً:\n\(issues)\n\nراجع الطبيب أو الصيدلي قبل البدء."
            isShowingFreeze = true
            NotificationService.shared.post(id: "conflict.\(DrugCatalog.normalizedKey(fullName))", title: "تعارض دوائي حرج", body: "جُمّدت جدولة \(fullName) بسبب تعارض مع الأدوية الحالية. راجع الطبيب.", level: .timeSensitive, thread: "safety")
            return
        }
        performSave()
    }

    private func keepBothAfterConsultation(_ duplicate: DuplicateMatch) {
        NotificationService.shared.post(id: "duplicate.\(DrugCatalog.normalizedKey(fullName))", title: "دواءان متشابهان في جدولك", body: "\(fullName) و\(duplicate.existingName): \(duplicate.shortTitle). أُضيفا معاً بناءً على مراجعة الطبيب.", thread: "safety")
        performSave()
    }

    private func notifyCaregiverAboutDuplicate(_ duplicate: DuplicateMatch) {
        let message = "تنبيه من تطبيق جرعة: عند إضافة \(fullName) تبيّن أنه \(duplicate.shortTitle) مع \(duplicate.existingName). أرجو مراجعة الطبيب أو الصيدلي قبل الاستمرار على الاثنين."
        sendSMS(message)
    }

    private func notifyCaregiverAboutConflict() {
        let issues = (analysis?.criticalIssues ?? []).map { "\($0.otherName): \($0.note)" }.joined(separator: " | ")
        sendSMS("تنبيه من تطبيق جرعة: تعارض دوائي حرج عند إضافة \(fullName). \(issues). لم تُجدول حتى مراجعة الطبيب.")
    }

    private func sendSMS(_ message: String) {
        let digits = PhoneDialer.normalizedDigits(caregiverPhone)
        guard !digits.isEmpty, let body = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed), let url = URL(string: "sms:\(digits)&body=\(body)") else { return }
        openURL(url)
    }

    /// التعرف التلقائي بعد الحفظ: المصادر الرسمية فقط (الهيئة وRxNorm)؛ اقتراح ذكاء الجهاز لا يُعتمد دون المستخدم.
    private func autoLearn(_ name: String) {
        Task {
            do {
                let result = try await DrugLookupService.lookup(name)
                guard result.source.isOfficial else {
                    AgentSupervisor.shared.log(.drugLookup, "تعرف تلقائي: \(name)", outcome: .info, detail: "اقتراح من \(result.source.title) بانتظار تأكيد المستخدم")
                    return
                }
                let entry = DrugLookupService.learn(result)
                AgentSupervisor.shared.log(.drugLookup, "تعرف تلقائي: \(name)", outcome: .accepted, detail: "\(entry.latinIngredient) · \(result.source.title)\(result.isClassVerified ? "" : " · الفئة غير محددة")", value: Double(result.confidence))
            } catch {
                AgentSupervisor.shared.log(.drugLookup, "تعرف تلقائي: \(name)", outcome: .failed, detail: error.localizedDescription)
            }
        }
    }

    private func performSave() {
        let times = doseTimes.sorted()
        let effectiveRule: RepeatRule = isOngoing ? rule : .daily
        var occurrences = ReminderItem.medicationOccurrences(title: fullName, detail: doseDetail, times: times, rule: effectiveRule, isCritical: isCritical)
        if let courseEndDate {
            occurrences = occurrences.filter { Calendar.current.startOfDay(for: $0.time) <= Calendar.current.startOfDay(for: courseEndDate) }
        }
        var schedule = MedicationSchedule(times: times, repeatRule: effectiveRule.scheduleRepeat())
        if case .once = effectiveRule, let firstDay = occurrences.first?.time { schedule.repeatRule = .once(Calendar.current.startOfDay(for: firstDay)) }

        // أي دواء يُجدول وليس في الكتالوج يُبحث عنه في المصادر الرسمية ويُضاف تلقائياً إن وُجد (بلا تأليف).
        if !isRecognized { autoLearn(trimmedName) }
        if let analysis {
            AgentSupervisor.shared.log(.scheduleAdvisor, "اقتراح أوقات لـ\(fullName)", outcome: hasManualTimes ? .overridden : .accepted, detail: analysis.suggestedTimes.map(\.reason).joined(separator: " / "), value: Double(dosesPerDay))
            if analysis.duplicate != nil { AgentSupervisor.shared.log(.scheduleAdvisor, "كشف ازدواجية: \(fullName)", outcome: .info) }
        }

        model.registerMedication(MedicationInfo(
            name: fullName,
            dosage: doseDetail,
            shape: pillShape,
            color: pillColor,
            instruction: instruction,
            packageSize: packageSize,
            remainingCount: effectiveStock,
            lowStockThreshold: max(1, Int((doseAmount * 3).rounded(.up))),
            isCritical: isCritical,
            courseEndDate: courseEndDate,
            schedule: schedule,
            dosageForm: form,
            doseAmount: doseAmount,
            dropSite: form == .drops ? dropSite : nil,
            openedAt: form.expiryAfterOpeningDays != nil ? .now : nil,
            courseStartDate: isOngoing ? nil : Calendar.current.startOfDay(for: .now)
        ))
        // لا تُجدول جرعات أكثر مما تغطيه العبوة؛ الباقي يُجدول تلقائياً بعد إعادة الصرف.
        if let saved = model.medicationInfo(named: fullName) {
            occurrences = model.capToStock(occurrences, for: saved)
        }
        model.add(occurrences)
        if !notificationsEnabled {

            NotificationService.shared.post(id: "noNotify.\(DrugCatalog.normalizedKey(fullName))", title: "جُدول \(fullName) بلا تنبيهات", body: "يمكنك تفعيل تنبيهاته لاحقاً من تفاصيل الدواء.", thread: "assistant")
        }
        onDismiss()
    }

    /// وصف الجرعة كما يُعرض في البطاقات: «حبة واحدة بعد الأكل»، «٥ مل مع الأكل».
    private var doseDetail: String {
        var parts = [form.doseText(amount: doseAmount, site: form == .drops ? dropSite : nil)]
        if instruction != .none { parts.append(instruction.title) }
        return parts.joined(separator: " ")
    }
}

// MARK: - عناصر المسار

/// شريط تقدم الخطوات الخمس مع عنوان الخطوة الحالية.
private struct StepProgress: View {
    let current: Int
    let total: Int
    let title: String

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                ForEach(1...total, id: \.self) { index in
                    Capsule()
                        .fill(index <= current ? JorahColor.success : Color.primary.opacity(0.1))
                        .frame(height: 6)
                }
            }
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(JorahColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.numericText())
        }
        .animation(.spring(duration: 0.3), value: current)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("الخطوة \(current) من \(total): \(title)")
    }
}

private struct SummaryRow: View {
    let symbolName: String
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbolName)
                .font(.body)
                .foregroundStyle(JorahColor.textSecondary)
                .frame(width: 24)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(JorahColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
    }
}

private struct SmallAction: View {
    let title: String
    let symbolName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) { SmallActionLabel(title: title, symbolName: symbolName) }
            .buttonStyle(.pressable)
    }
}

private struct SmallActionLabel: View {
    let title: String
    let symbolName: String

    var body: some View {
        Label(title, systemImage: symbolName)
            .font(.caption.weight(.semibold))
            .foregroundStyle(JorahColor.success)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(JorahColor.success.opacity(0.12), in: Capsule())
    }
}

#Preview {
    ZStack {
        JorahColor.background.ignoresSafeArea()
        CenteredModalContainer(onDismiss: {}) {
            AddMedicationView(model: HomeModel(items: ReminderItem.sampleItems()), onDismiss: {})
        }
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
