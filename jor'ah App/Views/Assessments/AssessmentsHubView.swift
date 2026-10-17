import SwiftUI

/// مركز «التقييمات الصحية»: الاختبارات المعرفية المتاحة مع آخر نتيجة لكل منها، وسجل النتائج السابقة.
struct AssessmentsHubView: View {
    let store: AssessmentStore
    let home: HomeModel
    let profile: MedicalProfile?

    /// معرّف الاختبار المفتوح حالياً (المعرّف وليس الاختبار نفسه لأن وجهة التنقل تتطلب قيمة قابلة للتجزئة).
    @State private var selectedID: String?

    var body: some View {
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    IntroCard()

                    ForEach(AssessmentCatalog.all) { assessment in
                        AssessmentCard(assessment: assessment, latest: store.latest(for: assessment.id)) {
                            selectedID = assessment.id
                        }
                    }

                    if !store.results.isEmpty {
                        HistoryCard(results: store.results, onDelete: { store.delete($0) })
                    }
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("التقييمات الصحية")
        .toolbarTitleDisplayMode(.inline)
        .navigationDestination(item: $selectedID) { id in
            if let assessment = AssessmentCatalog.assessment(id: id) {
                AssessmentRunView(assessment: assessment, store: store, home: home, profile: profile)
            }
        }
        .tint(JorahColor.tint)
    }
}

// MARK: - البطاقات

private struct IntroCard: View {
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "checklist.checked")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 52, height: 52)
                .background(JorahColor.primary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text("أجب عن أسئلة قصيرة واحصل على درجة")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text("لكل إجابة نقاط، ومجموعها يحدد مستوى الخطر مع نصائح عملية. الاختبارات منقولة من أدوات وزارة الصحة.")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

private struct AssessmentCard: View {
    let assessment: HealthAssessment
    let latest: AssessmentResult?
    let onStart: () -> Void

    var body: some View {
        FormCard(title: LocalizedStringKey(assessment.title), symbolName: assessment.symbolName, tint: JorahColor.appointment) {
            Text(assessment.summary)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 12) {
                Label("\(assessment.questions.count) أسئلة", systemImage: "list.number")
                Label("نحو \(assessment.estimatedMinutes) دقيقة", systemImage: "clock")
                Label("من \(assessment.maxScore) نقطة", systemImage: "sum")
            }
            .font(.caption)
            .foregroundStyle(JorahColor.textSecondary)
            .padding(.top, 6)

            if let latest {
                FormDivider()
                HStack(spacing: 10) {
                    ScoreBadge(score: latest.score, maxScore: latest.maxScore, level: latest.level, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("آخر نتيجة: \(latest.bandTitle)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                        Text(latest.date, format: .dateTime.weekday(.abbreviated).day().month().year())
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer()
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
            }

            PrimaryButton(title: latest == nil ? "ابدأ الاختبار" : "إعادة الاختبار", symbolName: "play.fill", tint: JorahColor.appointment, height: 48) {
                onStart()
            }
            .padding(.top, 10)
        }
    }
}

private struct HistoryCard: View {
    let results: [AssessmentResult]
    let onDelete: (AssessmentResult) -> Void

    var body: some View {
        FormCard(title: "سجل النتائج", symbolName: "clock.arrow.circlepath", tint: JorahColor.warning) {
            ForEach(Array(results.prefix(12).enumerated()), id: \.element.id) { index, result in
                HStack(spacing: 12) {
                    ScoreBadge(score: result.score, maxScore: result.maxScore, level: result.level, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(AssessmentCatalog.assessment(id: result.assessmentID)?.title ?? result.assessmentID)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(JorahColor.textPrimary)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            Text(result.bandTitle)
                            Text("•")
                            Text(result.date, format: .dateTime.day().month().year())
                        }
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                    }
                    Spacer()
                    IconButton(symbolName: "trash", label: "حذف النتيجة", tint: JorahColor.alert) {
                        withAnimation(.spring(duration: 0.25)) { onDelete(result) }
                    }
                }
                .frame(minHeight: JorahMetrics.minTouchTarget)
                if index < min(results.count, 12) - 1 { FormDivider() }
            }
        }
    }
}

/// دائرة الدرجة الملوّنة بمستوى الخطر، مشتركة بين القائمة وشاشة النتيجة.
struct ScoreBadge: View {
    let score: Int
    let maxScore: Int
    let level: AssessmentBand.Level
    var size: CGFloat = 44

    private var tint: Color {
        switch level {
        case .low: JorahColor.success
        case .elevated: JorahColor.warning
        case .high: JorahColor.alert
        }
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.2), lineWidth: size * 0.09)
            Circle()
                .trim(from: 0, to: maxScore > 0 ? CGFloat(score) / CGFloat(maxScore) : 0)
                .stroke(tint, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: size > 60 ? 2 : 0) {
                Text("\(score)")
                    .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                if size > 60 {
                    Text("من \(maxScore)")
                        .font(.system(size: size * 0.14, weight: .semibold))
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الدرجة \(score) من \(maxScore)")
    }
}

#Preview {
    NavigationStack {
        AssessmentsHubView(
            store: AssessmentStore(defaults: UserDefaults(suiteName: "preview") ?? .standard),
            home: HomeModel(items: ReminderItem.sampleItems()),
            profile: MedicalProfile(name: "عبدالله", ageGroup: .over60)
        )
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}
