import SwiftUI

/// تشغيل اختبار معرفي: سؤال واحد في كل شاشة بخيارات كبيرة تُظهر نقاطها،
/// ثم شاشة نتيجة بالدرجة الكلية وتفسيرها ونقاط كل سؤال، وحفظها في السجل.
struct AssessmentRunView: View {
    let assessment: HealthAssessment
    let store: AssessmentStore
    let home: HomeModel
    let profile: MedicalProfile?

    @State private var answers: [String: AssessmentAnswer] = [:]
    @State private var index = 0
    @State private var heightText = ""
    @State private var weightText = ""
    @State private var result: AssessmentResult?
    @State private var isAddingAppointment = false

    init(assessment: HealthAssessment, store: AssessmentStore, home: HomeModel, profile: MedicalProfile?) {
        self.assessment = assessment
        self.store = store
        self.home = home
        self.profile = profile
        _answers = State(initialValue: Self.prefilledAnswers(for: assessment, profile: profile))
    }

    /// الأسئلة المعروضة وفق الإجابات الحالية (سؤال سكري الحمل يظهر للإناث فقط).
    private var questions: [AssessmentQuestion] { assessment.visibleQuestions(given: answers) }
    private var current: AssessmentQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    private var isLast: Bool { index >= questions.count - 1 }
    private var canAdvance: Bool { current.map { answers[$0.id] != nil } ?? false }

    var body: some View {
        ZStack {
            AmbientBackground()

            if let result {
                AssessmentResultScreen(
                    assessment: assessment,
                    result: result,
                    onRetake: restart,
                    onAddAppointment: { isAddingAppointment = true }
                )
                .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else if let current {
                questionScreen(current)
                    .transition(.opacity)
            }
        }
        .navigationTitle(result == nil ? "السؤال \(index + 1) من \(questions.count)" : "النتيجة")
        .toolbarTitleDisplayMode(.inline)
        .animation(.spring(duration: 0.3), value: index)
        .animation(.spring(duration: 0.35), value: result)
        .centeredModal(isPresented: $isAddingAppointment) {
            AddAppointmentView(model: home, profile: profile, onDismiss: { isAddingAppointment = false })
        }
        .tint(JorahColor.tint)
    }

    // MARK: - شاشة السؤال

    private func questionScreen(_ question: AssessmentQuestion) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    ProgressBar(progress: Double(index + 1) / Double(max(questions.count, 1)))

                    VStack(alignment: .leading, spacing: 8) {
                        Text(question.text)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let detail = question.detail {
                            Text(detail)
                                .font(.footnote)
                                .foregroundStyle(JorahColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(JorahMetrics.cardPadding)
                    .glassCard()

                    switch question.kind {
                    case .singleChoice(let options):
                        VStack(spacing: 10) {
                            ForEach(options) { option in
                                OptionButton(option: option, isSelected: isSelected(option, for: question)) {
                                    select(option, for: question)
                                }
                            }
                        }
                    case .bodyMass(let bands):
                        BodyMassInput(heightText: $heightText, weightText: $weightText, bands: bands, answer: answers[question.id])
                            .onChange(of: heightText) { updateBodyMass(for: question, bands: bands) }
                            .onChange(of: weightText) { updateBodyMass(for: question, bands: bands) }
                    }

                    Text(assessment.disclaimer)
                        .font(.caption2)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            HStack(spacing: 10) {
                if index > 0 {
                    Button {
                        index -= 1
                    } label: {
                        Label("السابق", systemImage: "chevron.right")
                            .font(.headline)
                            .foregroundStyle(JorahColor.textPrimary)
                            .frame(width: 110, height: 54)
                            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }
                PrimaryButton(title: isLast ? "عرض النتيجة" : "التالي", symbolName: isLast ? "checkmark.circle.fill" : "chevron.left", tint: JorahColor.appointment, height: 54, cornerRadius: 16) {
                    advance()
                }
                .disabled(!canAdvance)
            }
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }

    // MARK: - المنطق

    private func isSelected(_ option: AssessmentOption, for question: AssessmentQuestion) -> Bool {
        if case .choice(let title, _) = answers[question.id] { return title == option.title }
        return false
    }

    private func select(_ option: AssessmentOption, for question: AssessmentQuestion) {
        withAnimation(.spring(duration: 0.25)) {
            answers[question.id] = .choice(optionTitle: option.title, points: option.points)
            // تغيير إجابة يتحكم في ظهور سؤال تابع يُسقط إجابة ذلك السؤال.
            for dependent in assessment.questions where dependent.dependsOn?.questionID == question.id && !dependent.applies(given: answers) {
                answers[dependent.id] = nil
            }
        }
    }

    private func updateBodyMass(for question: AssessmentQuestion, bands: [BodyMassBand]) {
        guard let height = BodyMassIndex.parse(heightText), let weight = BodyMassIndex.parse(weightText),
              let bmi = BodyMassIndex.value(heightCM: height, weightKG: weight),
              let band = BodyMassIndex.band(for: bmi, in: bands) else {
            answers[question.id] = nil
            return
        }
        answers[question.id] = .bodyMass(heightCM: height, weightKG: weight, bmi: bmi, bandTitle: band.title, points: band.points)
    }

    private func advance() {
        if isLast {
            let computed = assessment.result(from: answers)
            store.save(computed)
            withAnimation(.spring(duration: 0.35)) { result = computed }
        } else {
            index += 1
        }
    }

    private func restart() {
        withAnimation(.spring(duration: 0.3)) {
            result = nil
            index = 0
            heightText = ""
            weightText = ""
            answers = Self.prefilledAnswers(for: assessment, profile: profile)
        }
    }

    /// إجابات مبدئية مستنتجة من الملف الطبي (الفئة العمرية)، يمكن للمستخدم تغييرها.
    private static func prefilledAnswers(for assessment: HealthAssessment, profile: MedicalProfile?) -> [String: AssessmentAnswer] {
        guard let profile, assessment.id == AssessmentCatalog.prediabetesRisk.id,
              case .singleChoice(let options)? = assessment.questions.first(where: { $0.id == "age" })?.kind else { return [:] }
        let preset: String?
        switch profile.ageGroup {
        case .under18, .from18To39: preset = options.first?.title
        case .over60: preset = options.last?.title
        case .from40To59: preset = nil
        }
        guard let preset, let option = options.first(where: { $0.title == preset }) else { return [:] }
        return ["age": .choice(optionTitle: option.title, points: option.points)]
    }
}

// MARK: - عناصر السؤال

private struct ProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.08))
                Capsule()
                    .fill(JorahColor.appointment)
                    .frame(width: max(12, proxy.size.width * progress))
            }
        }
        .frame(height: 8)
        .animation(.spring(duration: 0.3), value: progress)
        .accessibilityHidden(true)
    }
}

/// خيار إجابة كبير يعرض نقاطه كما في أداة وزارة الصحة.
private struct OptionButton: View {
    let option: AssessmentOption
    let isSelected: Bool
    let action: () -> Void

    private var pointsText: String {
        switch option.points {
        case 0: "0"
        case 1: "نقطة"
        case 2: "نقطتان"
        default: "\(option.points) نقاط"
        }
    }

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? .white : JorahColor.textSecondary)
                Text(option.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(isSelected ? .white : JorahColor.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer()
                Text(pointsText)
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? .white : JorahColor.appointment)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background((isSelected ? Color.white.opacity(0.22) : JorahColor.appointment.opacity(0.12)), in: Capsule())
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 60)
            .background(
                isSelected ? AnyShapeStyle(JorahColor.appointment) : AnyShapeStyle(JorahColor.cardSurface),
                in: RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: JorahMetrics.innerCornerRadius, style: .continuous)
                    .strokeBorder(isSelected ? .clear : Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue("\(option.points) نقاط")
    }
}

/// إدخال الطول والوزن مع عرض مؤشر الكتلة والفئة ونقاطها فوراً.
private struct BodyMassInput: View {
    @Binding var heightText: String
    @Binding var weightText: String
    let bands: [BodyMassBand]
    let answer: AssessmentAnswer?

    var body: some View {
        FormCard(title: "الطول والوزن", symbolName: "figure.stand", tint: JorahColor.appointment) {
            HStack(spacing: 10) {
                Image(systemName: "ruler")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                TextField("الطول بالسنتيمتر (مثال: ١٦٥)", text: $heightText)
                    .keyboardType(.decimalPad)
                    .font(.body)
                    .foregroundStyle(JorahColor.textPrimary)
                Text("سم")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)
            FormDivider()
            HStack(spacing: 10) {
                Image(systemName: "scalemass")
                    .font(.body)
                    .foregroundStyle(JorahColor.textSecondary)
                    .frame(width: 24)
                TextField("الوزن بالكيلوغرام (مثال: ٨٠)", text: $weightText)
                    .keyboardType(.decimalPad)
                    .font(.body)
                    .foregroundStyle(JorahColor.textPrimary)
                Text("كغ")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .frame(minHeight: JorahMetrics.minTouchTarget)

            FormDivider()

            if case .bodyMass(_, _, let bmi, let bandTitle, let points)? = answer {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(bandTitle)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text("مؤشر كتلة الجسم \(bmi.formatted(.number.precision(.fractionLength(1))))")
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer()
                    Text(points == 0 ? "0" : (points == 1 ? "نقطة" : (points == 2 ? "نقطتان" : "\(points) نقاط")))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.appointment)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(JorahColor.appointment.opacity(0.12), in: Capsule())
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                .transition(.opacity)
            } else {
                Text("فئات الوزن: أقل من ٢٥ طبيعي (0)، ٢٥ – ٢٩٫٩ زيادة وزن (نقطة)، ٣٠ – ٣٩٫٩ سمنة (نقطتان)، ٤٠ فأكثر سمنة مفرطة (٣ نقاط).")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: JorahMetrics.minTouchTarget)
            }
        }
        .animation(.spring(duration: 0.25), value: answer)
    }
}

// MARK: - شاشة النتيجة

private struct AssessmentResultScreen: View {
    let assessment: HealthAssessment
    let result: AssessmentResult
    let onRetake: () -> Void
    let onAddAppointment: () -> Void

    @Environment(\.openURL) private var openURL

    private var band: AssessmentBand? { assessment.band(for: result.score) }

    private var tint: Color {
        switch result.level {
        case .low: JorahColor.success
        case .elevated: JorahColor.warning
        case .high: JorahColor.alert
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: JorahMetrics.cardSpacing) {
                VStack(spacing: 14) {
                    ScoreBadge(score: result.score, maxScore: result.maxScore, level: result.level, size: 132)
                    Text(result.bandTitle)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(tint)
                    Text(band?.message ?? "")
                        .font(.body)
                        .foregroundStyle(JorahColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
                .padding(JorahMetrics.cardPadding)
                .glassCard()
                .overlay(
                    RoundedRectangle(cornerRadius: JorahMetrics.cardCornerRadius, style: .continuous)
                        .strokeBorder(tint.opacity(0.4), lineWidth: 1.5)
                )

                if result.level != .low {
                    PrimaryButton(title: "إضافة موعد فحص مع الطبيب", symbolName: "calendar.badge.plus", tint: JorahColor.alert, height: 54, cornerRadius: 16) {
                        onAddAppointment()
                    }
                }

                if let advice = band?.advice, !advice.isEmpty {
                    FormCard(title: "ماذا تفعل الآن؟", symbolName: "lightbulb.fill", tint: JorahColor.warning) {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(advice, id: \.self) { tip in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.body)
                                        .foregroundStyle(JorahColor.warning)
                                        .frame(width: 24)
                                    Text(tip)
                                        .font(.subheadline)
                                        .foregroundStyle(JorahColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                FormCard(title: "نقاط كل سؤال", symbolName: "list.number", tint: JorahColor.appointment) {
                    ForEach(Array(result.rows.enumerated()), id: \.element.id) { index, row in
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(index + 1)")
                                .font(.caption.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(JorahColor.appointment)
                                .frame(width: 26, height: 26)
                                .background(JorahColor.appointment.opacity(0.12), in: Circle())
                            VStack(alignment: .leading, spacing: 3) {
                                Text(row.question)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(row.answer)
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Text("\(row.points) / \(row.maxPoints)")
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(row.points == 0 ? JorahColor.success : (row.points == row.maxPoints ? JorahColor.alert : JorahColor.warning))
                        }
                        .padding(.vertical, 8)
                        .accessibilityElement(children: .combine)
                        if index < result.rows.count - 1 { FormDivider() }
                    }
                }

                VStack(spacing: 8) {
                    Text(assessment.disclaimer)
                        .font(.caption2)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                    if let url = assessment.sourceURL {
                        Button {
                            openURL(url)
                        } label: {
                            Label("المصدر: \(assessment.sourceName)", systemImage: "link")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(JorahColor.tint)
                                .frame(minHeight: JorahMetrics.minTouchTarget)
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .padding(.horizontal, 8)

                Button {
                    onRetake()
                } label: {
                    Label("إعادة الاختبار", systemImage: "arrow.counterclockwise")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .glassCard(cornerRadius: JorahMetrics.innerCornerRadius)
                }
                .buttonStyle(.pressable)
            }
            .padding(.horizontal, JorahMetrics.screenMargin)
            .padding(.vertical, 8)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }
}

#Preview {
    NavigationStack {
        AssessmentRunView(
            assessment: AssessmentCatalog.prediabetesRisk,
            store: AssessmentStore(defaults: UserDefaults(suiteName: "preview") ?? .standard),
            home: HomeModel(items: ReminderItem.sampleItems()),
            profile: MedicalProfile(name: "عبدالله", ageGroup: .over60)
        )
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
