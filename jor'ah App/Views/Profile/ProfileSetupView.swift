import SwiftUI
import PhotosUI

/// شاشة إعداد الملف الشخصي الطبي: ثلاث خطوات (الهوية، الحالة الصحية، نمط الرعاية).
struct ProfileSetupView: View {
    let model: ProfileModel
    /// الاسم الأولي من حساب الدخول.
    let initialName: String

    /// عند التعديل من شاشة «ملفي الطبي»: الملف الحالي الذي تُملأ منه الخطوات.
    let existing: MedicalProfile?

    @Environment(\.dismiss) private var dismiss
    @State private var draft: MedicalProfile
    @State private var step: SetupStep = .identity
    @FocusState private var isEditingText: Bool
    /// نوافذ إضافة/تعديل الملف الطبي تُعرض من جذر الشاشة لتأخذ ارتفاعها كاملاً.
    @State private var isAddingRecord = false
    @State private var editingRecord: HospitalRecord?

    init(model: ProfileModel, initialName: String, initialStep: SetupStep = .identity, existing: MedicalProfile? = nil) {
        self.model = model
        self.initialName = initialName
        self.existing = existing
        _draft = State(initialValue: existing ?? MedicalProfile(name: initialName))
        _step = State(initialValue: initialStep)
    }

    private var isEditing: Bool { existing != nil }

    private var canContinue: Bool {
        switch step {
        case .identity: !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
        case .health, .care: true
        }
    }

    var body: some View {
        ZStack {
            AmbientBackground()

            VStack(spacing: 0) {
                if !isEditing {
                    SetupTopBar(onSkip: { finish() })
                }

                VStack(spacing: 20) {
                    SetupHeader(step: step)
                    StepProgressBar(current: step)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.bottom, 16)

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        switch step {
                        case .identity:
                            IdentityStep(
                                draft: $draft,
                                isEditingText: $isEditingText,
                                onAddRecord: { isAddingRecord = true },
                                onEditRecord: { editingRecord = $0 }
                            )
                        case .health:
                            HealthStep(draft: $draft, isEditingText: $isEditingText)
                        case .care:
                            CareStep(draft: $draft, isEditingText: $isEditingText)
                        }
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                    .id(step)
                    .transition(.asymmetric(
                        insertion: .move(edge: .leading).combined(with: .opacity),
                        removal: .move(edge: .trailing).combined(with: .opacity)
                    ))
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
                .animation(.spring(duration: 0.35), value: step)

                SetupNavigationButtons(
                    step: step,
                    canContinue: canContinue,
                    finalTitle: isEditing ? "حفظ التعديلات" : "حفظ وابدأ",
                    onBack: goBack,
                    onNext: goNext
                )
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
            }
            .padding(.top, isEditing ? 12 : 0)
        }
        .hospitalRecordEditor(records: $draft.hospitalRecords, isAdding: $isAddingRecord, editingRecord: $editingRecord)
        .toolbar(isAddingRecord || editingRecord != nil ? .hidden : .visible, for: .navigationBar)
        .navigationTitle(isEditing ? "تعديل الملف الطبي" : "")
        .toolbarTitleDisplayMode(.inline)
        .tint(JorahColor.tint)
    }

    private func goNext() {
        isEditingText = false
        if let next = step.next {
            withAnimation(.spring(duration: 0.35)) { step = next }
        } else {
            finish()
        }
    }

    private func goBack() {
        isEditingText = false
        if let previous = step.previous {
            withAnimation(.spring(duration: 0.35)) { step = previous }
        }
    }

    private func finish() {
        var profile = draft
        profile.name = profile.name.trimmingCharacters(in: .whitespaces)
        if profile.name.isEmpty { profile.name = initialName }
        // وضع الزهايمر يستخدم الواجهة الفاتحة دائماً وفق المواصفات.
        if profile.isAlzheimerModeEnabled { profile.prefersLightInterface = true }
        model.save(profile)
        if isEditing { dismiss() }
    }
}

// MARK: - الخطوات

enum SetupStep: Int, CaseIterable, Equatable {
    case identity
    case health
    case care

    var title: LocalizedStringKey {
        switch self {
        case .identity: "من أنت؟"
        case .health: "حالتك الصحية"
        case .care: "نمط الرعاية"
        }
    }

    var subtitle: LocalizedStringKey {
        switch self {
        case .identity: "اسمك وصورتك وفئتك العمرية لتخصيص التجربة"
        case .health: "اختر الأمراض المزمنة ليتكيّف التطبيق مع احتياجك"
        case .care: "فعّل وضع الرعاية الميسّر إن كان المريض من كبار السن"
        }
    }

    var symbolName: String {
        switch self {
        case .identity: "person.text.rectangle.fill"
        case .health: "heart.text.square.fill"
        case .care: "hand.raised.fill"
        }
    }

    var next: SetupStep? { SetupStep(rawValue: rawValue + 1) }
    var previous: SetupStep? { SetupStep(rawValue: rawValue - 1) }
}

/// شريط علوي بزر «تخطي» على اليسار، كما في شاشة الدخول.
private struct SetupTopBar: View {
    let onSkip: () -> Void

    var body: some View {
        HStack {
            Spacer()
            Button {
                onSkip()
            } label: {
                HStack(spacing: 4) {
                    Text("تخطي الآن")
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(JorahColor.textSecondary)
                .frame(minWidth: JorahMetrics.minTouchTarget, minHeight: JorahMetrics.minTouchTarget)
            }
            .buttonStyle(.pressable)
        }
        .frame(height: JorahMetrics.minTouchTarget)
        .padding(.horizontal, JorahMetrics.screenMargin)
    }
}

private struct SetupHeader: View {
    let step: SetupStep

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: step.symbolName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(JorahColor.tint)
                .frame(width: 48, height: 48)
                .background(JorahColor.tint.opacity(0.14), in: Circle())
                .contentTransition(.symbolEffect(.replace))
            Text(step.title)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(JorahColor.textPrimary)
            Text(step.subtitle)
                .font(.system(size: 14))
                .foregroundStyle(JorahColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .animation(.spring(duration: 0.3), value: step)
    }
}

/// مؤشر تقدم من ثلاث شرائح؛ المكتملة والحالية بالأخضر المريمي.
private struct StepProgressBar: View {
    let current: SetupStep

    var body: some View {
        HStack(spacing: 6) {
            ForEach(SetupStep.allCases, id: \.rawValue) { step in
                Capsule()
                    .fill(step.rawValue <= current.rawValue ? JorahColor.success : JorahColor.textSecondary.opacity(0.25))
                    .frame(height: 6)
            }
        }
        .animation(.spring(duration: 0.3), value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الخطوة \(current.rawValue + 1) من \(SetupStep.allCases.count)")
    }
}

/// أزرار التنقل أسفل الشاشة: «السابق» بحدود، و«التالي» أو «حفظ وابدأ» بالأخضر.
private struct SetupNavigationButtons: View {
    let step: SetupStep
    let canContinue: Bool
    let finalTitle: LocalizedStringKey
    let onBack: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if step.previous != nil {
                Button {
                    onBack()
                } label: {
                    Label("السابق", systemImage: "chevron.right")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .frame(width: 120, height: 54)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.2), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }

            PrimaryButton(
                title: step.next == nil ? finalTitle : "التالي",
                symbolName: step.next == nil ? "checkmark" : "chevron.left",
                tint: JorahColor.success,
                height: 54,
                cornerRadius: 16
            ) {
                onNext()
            }
            .disabled(!canContinue)
        }
        .animation(.spring(duration: 0.3), value: step)
    }
}

// MARK: - الخطوة الأولى: الهوية

private struct IdentityStep: View {
    @Binding var draft: MedicalProfile
    var isEditingText: FocusState<Bool>.Binding
    let onAddRecord: () -> Void
    let onEditRecord: (HospitalRecord) -> Void

    @State private var health = HealthKitService()
    @State private var isImporting = false
    @State private var importMessage: String?

    /// أقدم تاريخ ميلاد معقول وأحدثه (اليوم).
    private var birthDateRange: ClosedRange<Date> {
        let earliest = Calendar.current.date(byAdding: .year, value: -110, to: .now) ?? .distantPast
        return earliest...Date.now
    }

    var body: some View {
        ProfilePhotoPicker(photoData: $draft.photoData)

        FormCard(title: "البيانات الأساسية", symbolName: "person.fill", tint: JorahColor.tint) {
            IconTextField(symbolName: "textformat", placeholder: "الاسم الكامل", text: $draft.name)
                .focused(isEditingText)
                .adaptiveTextDirection(for: draft.name)
            FormDivider()

            // تاريخ الميلاد اختياري؛ عند تحديده تُضبط الفئة العمرية تلقائياً.
            if let birthDate = draft.birthDate {
                FormRow(symbolName: "calendar", title: "تاريخ الميلاد") {
                    HStack(spacing: 4) {
                        DatePicker(
                            "تاريخ الميلاد",
                            selection: Binding(get: { birthDate }, set: { setBirthDate($0) }),
                            in: birthDateRange,
                            displayedComponents: .date
                        )
                        .labelsHidden()
                        IconButton(symbolName: "xmark.circle.fill", label: "مسح تاريخ الميلاد", tint: JorahColor.textSecondary) {
                            withAnimation(.spring(duration: 0.25)) { draft.birthDate = nil }
                        }
                        .padding(.trailing, -10)
                    }
                }
                if let age = draft.ageYears {
                    Text("العمر \(age) سنة • الفئة: \(draft.ageGroup.title)")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Button {
                    withAnimation(.spring(duration: 0.25)) {
                        setBirthDate(Calendar.current.date(byAdding: .year, value: -60, to: .now) ?? .now)
                    }
                } label: {
                    Label("إضافة تاريخ الميلاد (يظهر على بطاقة التعريف)", systemImage: "calendar.badge.plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.tint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                FormDivider()
                FormRow(symbolName: "birthday.cake", title: "الفئة العمرية") {
                    Picker("الفئة العمرية", selection: $draft.ageGroup) {
                        ForEach(AgeGroup.allCases) { group in
                            Text(group.title).tag(group)
                        }
                    }
                    .labelsHidden()
                }
            }

            FormDivider()

            FormRow(symbolName: "drop.fill", title: "فصيلة الدم") {
                Picker("فصيلة الدم", selection: $draft.bloodType) {
                    Text("غير محددة").tag(BloodType?.none)
                    ForEach(BloodType.allCases) { type in
                        Text(type.title).tag(BloodType?.some(type))
                    }
                }
                .labelsHidden()
            }
        }

        // أرقام الملفات الطبية لدى المستشفيات؛ ترتبط بها المواعيد لاحقاً.
        HospitalRecordsCard(records: draft.hospitalRecords, onAdd: onAddRecord, onEdit: onEditRecord)

        // استيراد من صحتي: Apple لا تسمح بالكتابة في الهوية الطبية، لكن تسمح بقراءة تفاصيلها الصحية.
        if HealthKitService.isAvailable {
            FormCard(title: "من تطبيق صحتي", symbolName: "heart.fill", tint: JorahColor.alert) {
                Text("اجلب تاريخ الميلاد وفصيلة الدم من «التفاصيل الصحية» في صحتي، وهي البيانات نفسها التي تظهر في هويتك الطبية.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
                PrimaryButton(title: isImporting ? "جارٍ الاستيراد…" : "استيراد من صحتي", symbolName: "square.and.arrow.down", tint: JorahColor.alert, height: 48) {
                    importFromHealth()
                }
                .disabled(isImporting)
                if let importMessage {
                    Text(importMessage)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .padding(.top, 8)
                        .transition(.opacity)
                }
            }
            .animation(.spring(duration: 0.3), value: importMessage)
        }
    }

    private func setBirthDate(_ date: Date) {
        draft.birthDate = date
        if let age = draft.ageYears { draft.ageGroup = AgeGroup.matching(age: age) }
    }

    private func importFromHealth() {
        isImporting = true
        Task {
            let details = await health.fetchHealthDetails()
            isImporting = false
            withAnimation(.spring(duration: 0.3)) {
                if let birthDate = details.birthDate { setBirthDate(birthDate) }
                if let bloodType = details.bloodType { draft.bloodType = bloodType }
                if details.isEmpty {
                    importMessage = "لم نجد تاريخ الميلاد أو فصيلة الدم في صحتي. أضفهما من صحتي ← الملخص ← صورتك ← التفاصيل الصحية، أو اسمح لجرعة بقراءتهما."
                } else {
                    var imported: [String] = []
                    if details.birthDate != nil { imported.append("تاريخ الميلاد") }
                    if details.bloodType != nil { imported.append("فصيلة الدم") }
                    importMessage = "تم استيراد \(imported.joined(separator: " و")) من صحتي."
                }
            }
        }
    }
}

/// صورة الملف الشخصي: دائرة 96 نقطة مع زر كاميرا صغير لاختيار صورة من المكتبة.
private struct ProfilePhotoPicker: View {
    @Binding var photoData: Data?
    @State private var selection: PhotosPickerItem?

    var body: some View {
        PhotosPicker(selection: $selection, matching: .images) {
            ZStack(alignment: .bottomTrailing) {
                ProfileAvatar(photoData: photoData, size: 96)
                Image(systemName: "camera.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(JorahColor.primary, in: Circle())
                    .overlay(Circle().strokeBorder(JorahColor.background, lineWidth: 3))
            }
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(photoData == nil ? "إضافة صورة الملف الشخصي" : "تغيير صورة الملف الشخصي")
        .onChange(of: selection) {
            guard let selection else { return }
            Task { photoData = await ProfileImageLoader.thumbnailData(from: selection) }
        }
    }
}

/// الصورة الشخصية أو أيقونة بديلة داخل دائرة.
struct ProfileAvatar: View {
    let photoData: Data?
    let size: CGFloat
    /// صورة حساب الدخول (Google مثلاً) تُستخدم إن لم تُضَف صورة شخصية في الملف الطبي.
    var photoURL: URL? = nil

    var body: some View {
        Group {
            if let photoData, let image = PlatformImage.make(from: photoData) {
                image
                    .resizable()
                    .scaledToFill()
            } else if let photoURL {
                AsyncImage(url: photoURL) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                    } else {
                        fallbackIcon
                    }
                }
            } else {
                fallbackIcon
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(JorahColor.tint.opacity(0.3), lineWidth: 1.5))
    }

    private var fallbackIcon: some View {
        Image(systemName: "person.fill")
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(JorahColor.tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(JorahColor.tint.opacity(0.14))
    }
}

// MARK: - الخطوة الثانية: الحالة الصحية

private struct HealthStep: View {
    @Binding var draft: MedicalProfile
    var isEditingText: FocusState<Bool>.Binding

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 10)]

    var body: some View {
        FormCard(title: "الأمراض المزمنة", symbolName: "heart.text.square.fill", tint: JorahColor.alert) {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(ChronicCondition.allCases) { condition in
                    ConditionChip(
                        condition: condition,
                        isSelected: draft.conditions.contains(condition)
                    ) {
                        if draft.conditions.contains(condition) {
                            draft.conditions.remove(condition)
                        } else {
                            draft.conditions.insert(condition)
                        }
                    }
                }
            }
            .padding(.top, 4)
            Text("يمكنك اختيار أكثر من حالة أو تركها فارغة.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.top, 10)
        }

        FormCard(title: "الحساسية", symbolName: "allergens", tint: JorahColor.alert) {
            IconTextField(symbolName: "text.alignright", placeholder: "حساسية أدوية أو أطعمة، مثل البنسلين (اختياري)", text: $draft.allergies)
                .focused(isEditingText)
                .adaptiveTextDirection(for: draft.allergies)
        }

        FormCard(title: "ملاحظات صحية", symbolName: "note.text", tint: JorahColor.warning) {
            IconTextField(symbolName: "text.alignright", placeholder: "عمليات سابقة، أمراض أخرى… (اختياري)", text: $draft.healthNotes)
                .focused(isEditingText)
                .adaptiveTextDirection(for: draft.healthNotes)
        }
    }
}

/// رقاقة اختيار لحالة مزمنة واحدة بأيقونة ونص.
private struct ConditionChip: View {
    let condition: ChronicCondition
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            withAnimation(.spring(duration: 0.25)) { action() }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: condition.symbolName)
                    .font(.caption.weight(.semibold))
                Text(condition.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: JorahMetrics.minTouchTarget)
            .background(
                isSelected ? AnyShapeStyle(JorahColor.alert) : AnyShapeStyle(Color.primary.opacity(0.06)),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(isSelected ? .clear : Color.primary.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - الخطوة الثالثة: نمط الرعاية

private struct CareStep: View {
    @Binding var draft: MedicalProfile
    var isEditingText: FocusState<Bool>.Binding

    var body: some View {
        AlzheimerModeCard(isEnabled: $draft.isAlzheimerModeEnabled)

        if draft.isAlzheimerModeEnabled {
            FormCard(title: "مقدم الرعاية", symbolName: "person.2.fill", tint: JorahColor.tint) {
                AuthTextField(symbolName: "phone", placeholder: "رقم جوال القريب للاتصال السريع", text: $draft.caregiverPhone, contentType: .telephoneNumber, keyboard: .phonePad)
                    .focused(isEditingText)
                Text("يظهر زر الاتصال بهذا الرقم بحجم كبير في شاشة المريض.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .padding(.top, 8)
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }

        FormCard(title: "نمط الواجهة", symbolName: "circle.lefthalf.filled", tint: JorahColor.warning) {
            Toggle(isOn: $draft.prefersLightInterface) {
                Label("واجهة فاتحة دافئة لكبار السن", systemImage: "sun.max.fill")
                    .foregroundStyle(JorahColor.textPrimary)
            }
            .tint(JorahColor.warning)
            .frame(minHeight: JorahMetrics.minTouchTarget)
            .disabled(draft.isAlzheimerModeEnabled)
            Text(draft.isAlzheimerModeEnabled
                 ? "الوضع المبسّط يستخدم الواجهة الفاتحة تلقائياً."
                 : "الوضع الافتراضي داكن هادئ، ويمكنك التبديل لاحقاً من الإعدادات.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
        }
        .animation(.spring(duration: 0.3), value: draft.isAlzheimerModeEnabled)
    }
}

/// بطاقة بارزة لتفعيل الوضع المبسّط (الزهايمر، كبار السن، الأمراض المزمنة) بنقرة واحدة.
private struct AlzheimerModeCard: View {
    @Binding var isEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "brain.head.profile")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(isEnabled ? JorahColor.success : JorahColor.primary, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text("الوضع المبسّط")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("واجهة بثلاثة عناصر كبيرة فقط وربط بمقدم رعاية، تناسب الزهايمر وكبار السن وأصحاب الأمراض المزمنة")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                Spacer()
                Toggle("الوضع المبسّط", isOn: $isEnabled)
                    .labelsHidden()
                    .tint(JorahColor.success)
            }

            VStack(alignment: .leading, spacing: 8) {
                FeatureLine(symbolName: "pills.fill", text: "الجرعة الحالية بصورة الحبة ولونها بحجم كبير")
                FeatureLine(symbolName: "phone.fill", text: "زر اتصال سريع بالقريب")
                FeatureLine(symbolName: "house.fill", text: "زر «طريقي إلى البيت» وتنبيه القريب عند الخروج من النطاق الآمن")
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
        .overlay(
            RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous)
                .strokeBorder(isEnabled ? JorahColor.success.opacity(0.6) : .clear, lineWidth: 1.5)
        )
        .animation(.spring(duration: 0.3), value: isEnabled)
    }
}

private struct FeatureLine: View {
    let symbolName: String
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(JorahColor.success)
                .frame(width: 20, height: 20)
            Text(text)
                .font(.footnote)
                .foregroundStyle(JorahColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - تحميل الصورة وتصغيرها

/// يحوّل العنصر المختار إلى بيانات صورة مصغّرة مناسبة للحفظ المحلي.
enum ProfileImageLoader {
    /// `maxSize` هو أكبر بُعد للصورة الناتجة بالنقاط (300 للصور الشخصية، أكبر للمرفقات).
    static func thumbnailData(from item: PhotosPickerItem, maxSize: CGFloat = 300) async -> Data? {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        #if canImport(UIKit)
        if let image = UIImage(data: data) {
            let scale = min(1, maxSize / max(image.size.width, image.size.height))
            let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            if let thumbnail = await image.byPreparingThumbnail(ofSize: target) {
                return thumbnail.jpegData(compressionQuality: 0.85)
            }
        }
        #endif
        return data
    }
}

/// صورة تعمل على iOS وmacOS من بيانات خام.
enum PlatformImage {
    static func make(from data: Data) -> Image? {
        #if canImport(UIKit)
        guard let image = UIImage(data: data) else { return nil }
        return Image(uiImage: image)
        #elseif canImport(AppKit)
        guard let image = NSImage(data: data) else { return nil }
        return Image(nsImage: image)
        #else
        return nil
        #endif
    }
}

#Preview("الوضع الداكن") {
    ProfileSetupView(model: ProfileModel(defaults: UserDefaults(suiteName: "preview") ?? .standard), initialName: "عبدالله")
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("الوضع الفاتح") {
    ProfileSetupView(model: ProfileModel(defaults: UserDefaults(suiteName: "preview") ?? .standard), initialName: "عبدالله")
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}

#Preview("الحالة الصحية") {
    ProfileSetupView(model: ProfileModel(defaults: UserDefaults(suiteName: "preview") ?? .standard), initialName: "عبدالله", initialStep: .health)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.dark)
}

#Preview("نمط الرعاية") {
    ProfileSetupView(model: ProfileModel(defaults: UserDefaults(suiteName: "preview") ?? .standard), initialName: "عبدالله", initialStep: .care)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .preferredColorScheme(.light)
}
