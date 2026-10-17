import SwiftUI

/// شاشة «مشرف الوكلاء الأذكياء»: درجة الصحة العامة، ثم بطاقة لكل وكيل بدوره ومسؤولياته ومقاييس جودته
/// والمشكلات المرصودة وتصحيحات تُطبَّق بلمسة، وسجل نشاطه الأخير، وأخيراً المعايير الحالية.
struct AgentSupervisorView: View {
    let home: HomeModel
    let insights: InsightsAgent
    let monitor: SafeZoneMonitor
    var cloudUID: String? = nil

    @Environment(CareFeedStore.self) private var careFeed: CareFeedStore?
    @Environment(DoseCheckInStore.self) private var doseCheckIns: DoseCheckInStore?
    @State private var supervisor = AgentSupervisor.shared
    @State private var expanded: Set<SupervisedAgent> = []
    @State private var isConfirmingReset = false

    private var reviews: [AgentReview] {
        supervisor.review(SupervisorInput(
            home: home,
            insights: insights,
            zoneEvents: monitor.events,
            careEvents: cloudUID.flatMap { careFeed?.events(for: $0) } ?? [],
            doseCheckIns: doseCheckIns?.entries ?? []
        ))
    }

    var body: some View {
        let reviews = reviews
        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    OverallCard(score: supervisor.overallScore(reviews), reviews: reviews, pendingCorrections: reviews.reduce(0) { $0 + $1.corrections.count })

                    DistributionCard(review: supervisor.distributionReview(), metTargets: reviews.flatMap(\.compliance).filter { $0.isMet == true }.count, totalTargets: reviews.flatMap(\.compliance).count)


                    ForEach(reviews) { review in
                        AgentCard(
                            review: review,
                            isExpanded: expanded.contains(review.agent),
                            recentLog: Array(supervisor.entries(for: review.agent).prefix(6)),
                            onToggle: { withAnimation(.spring(duration: 0.3)) { if !expanded.insert(review.agent).inserted { expanded.remove(review.agent) } } },
                            onApply: { correction in withAnimation(.spring(duration: 0.3)) { supervisor.applyCorrection(correction) } }
                        )
                    }

                    PolicyCard(policy: supervisor.policy, appliedCount: supervisor.appliedCorrections.count) { isConfirmingReset = true }

                    Text("المشرف يعمل على الجهاز فقط: يقرأ سجل الوكلاء وبيانات التطبيق ويضبط معاييرهم. لا يُرسل شيء إلى أي خادم.")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("مشرف الوكلاء")
        .toolbarTitleDisplayMode(.inline)
        .alert("إعادة المعايير الافتراضية؟", isPresented: $isConfirmingReset) {
            Button("إعادة الضبط", role: .destructive) { supervisor.resetPolicy() }
            Button("تراجع", role: .cancel) {}
        } message: {
            Text("تُلغى كل التصحيحات المطبَّقة ويعود كل وكيل إلى معاييره الأصلية.")
        }
        .tint(JorahColor.tint)
    }
}

// MARK: - البطاقات

private struct OverallCard: View {
    let score: Int?
    let reviews: [AgentReview]
    let pendingCorrections: Int

    private var tint: Color {
        guard let score else { return JorahColor.textSecondary }
        return score >= 80 ? JorahColor.success : (score >= 60 ? JorahColor.warning : JorahColor.alert)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(tint.opacity(0.15), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: CGFloat(score ?? 0) / 100)
                        .stroke(tint, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text(score.map { "\($0)" } ?? "—")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.textPrimary)
                }
                .frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 4) {
                    Text("جودة عمل الوكلاء")
                        .font(.headline)
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(score == nil ? "لا تكفي البيانات بعد؛ استخدم التطبيق أياماً ليحلل المشرف عمل الوكلاء." : "\(reviews.filter { $0.status.isHealthy && $0.score != nil }.count) وكيل بجودة عالية · \(reviews.filter { !$0.status.isHealthy }.count) يحتاج ضبطاً")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if pendingCorrections > 0 {
                        Label("\(pendingCorrections) تصحيح مقترح", systemImage: "wand.and.stars")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color(hex: 0x6B4E9E))
                    }
                }
                Spacer(minLength: 0)
            }
            Text("المشرف يعرّف دور كل وكيل، يسجّل أعماله، يقيس دقته من نتائج المستخدم الفعلية، ويصحّح معاييره عند الحاجة.")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

private struct AgentCard: View {
    let review: AgentReview
    let isExpanded: Bool
    let recentLog: [AgentLogEntry]
    let onToggle: () -> Void
    let onApply: (AgentReview.Correction) -> Void

    private let arabic = Locale(identifier: "ar")

    private var tint: Color {
        guard let score = review.score else { return JorahColor.textSecondary }
        return score >= 80 ? JorahColor.success : (score >= 60 ? JorahColor.warning : JorahColor.alert)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onToggle) {
                HStack(spacing: 12) {
                    Image(systemName: review.agent.symbolName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(tint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(review.agent.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(JorahColor.textPrimary)
                        HStack(spacing: 6) {
                            Text(review.status.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(tint)
                            if !review.issues.isEmpty {
                                Text("· \(review.issues.count) ملاحظة")
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            if !review.corrections.isEmpty {
                                Text("· \(review.corrections.count) تصحيح")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color(hex: 0x6B4E9E))
                            }
                        }
                    }
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(review.score.map { "\($0)" } ?? "—")
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(tint)
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(JorahColor.textSecondary)
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityHint("يعرض دور الوكيل ومقاييسه")

            Text(review.agent.role)
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    if let file = review.instructions {
                        FormDivider()
                        SectionLabel(title: "ملف التعليمات: \(file.agent.rawValue).md", symbolName: "doc.text")
                        if !file.role.isEmpty {
                            Text(file.role)
                                .font(.subheadline)
                                .foregroundStyle(JorahColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if !file.rules.isEmpty {
                            Text("القواعد")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(JorahColor.textSecondary)
                                .padding(.top, 4)
                            ForEach(file.rules, id: \.self) { rule in
                                Label(rule, systemImage: "checkmark.shield")
                                    .font(.footnote)
                                    .foregroundStyle(JorahColor.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        if !review.compliance.isEmpty {
                            Text("الالتزام بمعايير الجودة")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(JorahColor.textSecondary)
                                .padding(.top, 4)
                            ForEach(review.compliance) { item in
                                HStack(spacing: 8) {
                                    Image(systemName: item.isMet == nil ? "circle.dashed" : (item.isMet == true ? "checkmark.circle.fill" : "xmark.circle.fill"))
                                        .foregroundStyle(item.isMet == nil ? JorahColor.textSecondary : (item.isMet == true ? JorahColor.success : JorahColor.alert))
                                    Text(item.target.title)
                                        .font(.footnote)
                                        .foregroundStyle(JorahColor.textPrimary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 4)
                                    Text("\(item.actual.map { $0.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? "—") / \(item.target.thresholdText)")
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .foregroundStyle(JorahColor.textSecondary)
                                }
                                .frame(minHeight: 28)
                            }
                        }
                        if !file.handoffs.isEmpty {
                            Text("التسليم والتصعيد")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(JorahColor.textSecondary)
                                .padding(.top, 4)
                            ForEach(file.handoffs) { handoff in
                                HStack(alignment: .top, spacing: 6) {
                                    Text(handoff.trigger)
                                        .font(.footnote)
                                        .foregroundStyle(JorahColor.textPrimary)
                                    Image(systemName: "arrow.left")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(JorahColor.textSecondary)
                                        .padding(.top, 3)
                                    Text(handoff.target)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(Color(hex: 0x6B4E9E))
                                }
                                .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    FormDivider()
                    SectionLabel(title: "المسؤوليات", symbolName: "list.bullet")
                    ForEach(review.instructions?.tasks ?? review.agent.responsibilities, id: \.self) { item in

                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(tint).frame(width: 6, height: 6).padding(.top, 7)
                            Text(item)
                                .font(.subheadline)
                                .foregroundStyle(JorahColor.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    FormDivider()
                    SectionLabel(title: "تحليل البيانات (٣٠ يوماً)", symbolName: "chart.bar.xaxis")
                    ForEach(review.metrics) { metric in
                        HStack {
                            Text(metric.title)
                                .font(.subheadline)
                                .foregroundStyle(JorahColor.textSecondary)
                            Spacer()
                            Text(metric.value)
                                .font(.subheadline.weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(metric.isGood == nil ? JorahColor.textPrimary : (metric.isGood == true ? JorahColor.success : JorahColor.alert))
                        }
                        .frame(minHeight: 30)
                    }

                    if !review.issues.isEmpty {
                        FormDivider()
                        SectionLabel(title: "ملاحظات المشرف", symbolName: "exclamationmark.bubble")
                        ForEach(review.issues, id: \.self) { issue in
                            Label(issue, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(JorahColor.warning)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if !review.corrections.isEmpty {
                        FormDivider()
                        SectionLabel(title: "تصحيحات مقترحة", symbolName: "wand.and.stars")
                        ForEach(review.corrections) { correction in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(correction.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text(correction.rationale)
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Button {
                                    onApply(correction)
                                } label: {
                                    Label("تطبيق التصحيح", systemImage: "checkmark.circle.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(minHeight: JorahMetrics.minTouchTarget)
                                        .background(Color(hex: 0x6B4E9E), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .buttonStyle(.pressable)
                            }
                            .padding(10)
                            .background(Color(hex: 0x6B4E9E).opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }

                    FormDivider()
                    SectionLabel(title: "آخر النشاط (\(review.activityCount) خلال ٣٠ يوماً)", symbolName: "clock.arrow.circlepath")
                    if recentLog.isEmpty {
                        Text("لا نشاط مسجّل بعد.")
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                    }
                    ForEach(recentLog) { entry in
                        HStack(alignment: .top, spacing: 8) {
                            Text(entry.outcome.title)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(outcomeTint(entry.outcome))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(outcomeTint(entry.outcome).opacity(0.14), in: Capsule())
                            VStack(alignment: .leading, spacing: 1) {
                                Text(entry.action)
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textPrimary)
                                if let detail = entry.detail {
                                    Text(detail)
                                        .font(.caption2)
                                        .foregroundStyle(JorahColor.textSecondary)
                                        .lineLimit(2)
                                }
                            }
                            Spacer(minLength: 0)
                            Text(entry.date, format: .relative(presentation: .named).locale(arabic))
                                .font(.caption2)
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }

    private func outcomeTint(_ outcome: AgentOutcome) -> Color {
        switch outcome {
        case .accepted: JorahColor.success
        case .overridden: JorahColor.warning
        case .failed: JorahColor.alert
        case .info: JorahColor.textSecondary
        }
    }
}

private struct SectionLabel: View {
    let title: String
    let symbolName: String

    var body: some View {
        Label(title, systemImage: symbolName)
            .font(.caption.weight(.bold))
            .foregroundStyle(JorahColor.textSecondary)
    }
}

/// المعايير الحالية التي يقرؤها الوكلاء، مع عدد التصحيحات المطبَّقة وزر إعادة الضبط.
private struct PolicyCard: View {
    let policy: SupervisorPolicy
    let appliedCount: Int
    let onReset: () -> Void

    var body: some View {
        FormCard(title: "المعايير الحالية", symbolName: "slider.horizontal.3", tint: Color(hex: 0x6B4E9E)) {
            PolicyRow(title: "مهلة التأخر قبل اعتبار الجرعة متأخرة", value: "\(policy.overdueGraceMinutes) د")
            FormDivider()
            PolicyRow(title: "تنبيه القريب بعد تكرار السؤال", value: "\(policy.repeatQuestionThreshold) مرات/ساعة")
            FormDivider()
            PolicyRow(title: "حد ثقة التعرف على الدواء", value: "\(policy.drugLookupMinConfidence)")
            FormDivider()
            PolicyRow(title: "تطبيق الأوقات المقترحة تلقائياً", value: policy.autoApplySuggestedTimes ? "نعم" : "لا")
            FormDivider()
            PolicyRow(title: "متابعات الوضع المبسّط بعد الجرعة", value: policy.simplifiedFollowUpMinutes.map { "\($0)" }.joined(separator: "، ") + " د")
            FormDivider()
            PolicyRow(title: "نافذة تحليل الأنماط", value: "\(policy.insightsLookbackDays) يوماً")
            FormDivider()
            PolicyRow(title: "حساسية النبرة في وكيل الرعاية", value: ["", "هادئة", "متوسطة", "حساسة"][min(3, max(1, policy.careAgentToneSensitivity))])
            FormDivider()
            PolicyRow(title: "مهلة الآخرين بعد تنبيه الأقرب", value: "\(policy.nearestFirstDelayMinutes) د")
            Text(appliedCount == 0 ? "لم يُطبَّق أي تصحيح بعد؛ كل الوكلاء على معاييرهم الافتراضية." : "طُبّق \(appliedCount) تصحيح من المشرف.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .padding(.top, 8)
            if appliedCount > 0 {
                Button(action: onReset) {
                    Label("إعادة المعايير الافتراضية", systemImage: "arrow.counterclockwise")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.alert)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: JorahMetrics.minTouchTarget)
                }
                .buttonStyle(.pressable)
            }
        }
    }
}

private struct PolicyRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(JorahColor.textSecondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(JorahColor.textPrimary)
        }
        .frame(minHeight: 32)
    }
}

#Preview {
    NavigationStack {
        AgentSupervisorView(home: HomeModel(items: ReminderItem.sampleItems()), insights: InsightsAgent(defaults: UserDefaults(suiteName: "preview") ?? .standard), monitor: SafeZoneMonitor(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
}

/// مراجعة توزيع المهام من ملفات التعليمات: التداخل بين الوكلاء، تسليمات إلى وكيل غير معرّف، والوكلاء بلا ملف.
private struct DistributionCard: View {
    let review: TaskDistributionReview
    let metTargets: Int
    let totalTargets: Int

    private var isClean: Bool { review.overlaps.isEmpty && review.brokenHandoffs.isEmpty && review.agentsWithoutInstructions.isEmpty }

    var body: some View {
        FormCard(title: "توزيع المهام من ملفات التعليمات", symbolName: "point.3.connected.trianglepath.dotted", tint: Color(hex: 0x6B4E9E)) {
            HStack(spacing: 10) {
                DistributionStat(value: "\(SupervisedAgent.allCases.count - review.agentsWithoutInstructions.count)/\(SupervisedAgent.allCases.count)", title: "ملفات تعليمات")
                DistributionStat(value: "\(review.totalTasks)", title: "مهمة موزّعة")
                DistributionStat(value: totalTargets == 0 ? "—" : "\(metTargets)/\(totalTargets)", title: "معايير متحققة")
            }
            .padding(.vertical, 4)

            if isClean {
                Label("لا تداخل في المهام، وكل قواعد التسليم تشير إلى وكيل معرّف.", systemImage: "checkmark.seal.fill")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.success)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
            ForEach(review.overlaps) { overlap in
                Label("«\(overlap.keyword)» تظهر في مهام: \(overlap.agents.map(\.shortTitle).joined(separator: "، ")). راجع أن أحدهم المالك والباقون يسلّمون إليه.", systemImage: "arrow.triangle.branch")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            ForEach(review.brokenHandoffs) { broken in
                Label("\(broken.from.shortTitle) يسلّم إلى «\(broken.target)» وهو غير معرّف في الملفات.", systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.alert)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            ForEach(review.agentsWithoutInstructions) { agent in
                Label("\(agent.title) بلا ملف تعليمات؛ يُراجَع بالدور المضمّن فقط.", systemImage: "doc.badge.ellipsis")
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            Text("ملفات التعليمات في مجلد Agents داخل التطبيق (ملف Markdown لكل وكيل): الدور، المهام، القواعد، معايير الجودة بصيغة «مفتاح ≥ قيمة»، وقواعد التسليم بصيغة «المحفّز → الوكيل».")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }
}

private struct DistributionStat: View {
    let value: String
    let title: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Color(hex: 0x6B4E9E))
            Text(title)
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 60)
        .background(Color(hex: 0x6B4E9E).opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
