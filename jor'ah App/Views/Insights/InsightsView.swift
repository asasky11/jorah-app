import SwiftUI

/// شاشة مساعد الرعاية الذكي: ملخص الفترة، الأنماط السلوكية المكتشفة مع اعتماد التعديلات،
/// ونصائح يومية بسيطة لمقدم الرعاية. التحليل يتم على الجهاز فقط.
struct InsightsView: View {
    let agent: InsightsAgent
    let home: HomeModel
    let monitor: SafeZoneMonitor
    let caregivers: CaregiverModel
    let profile: MedicalProfile?

    @State private var appliedMessage: String?
    @Environment(DoseCheckInStore.self) private var doseCheckIns: DoseCheckInStore?
    @Environment(DailyCheckInStore.self) private var dailyCheckIns: DailyCheckInStore?

    var body: some View {
        let report = agent.analyze(home: home, monitor: monitor, caregivers: caregivers, profile: profile)
        let responseReport = MedicationResponseAgent.analyze(
            home: home, doseCheckIns: doseCheckIns?.entries ?? [], dailyCheckIns: dailyCheckIns?.entries ?? [], profile: profile
        )
        let actionable = report.insights.filter { $0.action != nil }

        ZStack {
            AmbientBackground()

            ScrollView {
                VStack(spacing: JorahMetrics.cardSpacing) {
                    AgentHeaderCard(report: report)

                    AdherenceTrendCard(last7: report.adherenceLast7, previous7: report.adherencePrevious7)

                    MedicationResponseSummaryCard(report: responseReport)

                    InsightsSection(insights: report.insights, agent: agent) { insight in
                        apply(insight)
                    }

                    TipsSection(tips: report.tips)

                    NavigationLink(value: ProfileRoute.settings) {
                        HStack(spacing: 12) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(JorahColor.primary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("تخصيص يدوي")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(JorahColor.textPrimary)
                                Text("التنبيهات والمظهر ووضع الرعاية من الإعدادات")
                                    .font(.caption)
                                    .foregroundStyle(JorahColor.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.left")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(JorahColor.textSecondary)
                        }
                        .padding(JorahMetrics.cardPadding)
                        .glassCard()
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.pressable)

                    Label("يُحلَّل كل شيء على هذا الجهاز فقط، ولا تُرسل أي بيانات صحية إلى الخارج.", systemImage: "lock.shield")
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(.horizontal, JorahMetrics.screenMargin)
                .padding(.vertical, 8)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .animation(.spring(duration: 0.35), value: report.insights)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                if !actionable.isEmpty {
                    PrimaryButton(
                        title: "اعتماد كل التعديلات المقترحة (\(actionable.count))",
                        symbolName: "sparkles",
                        tint: JorahColor.success,
                        height: 54,
                        cornerRadius: 16
                    ) {
                        actionable.forEach(apply)
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial)
                }
            }
        }
        .navigationTitle("مساعد الرعاية الذكي")
        .toolbarTitleDisplayMode(.inline)
        .alert("تم الاعتماد", isPresented: Binding(get: { appliedMessage != nil }, set: { if !$0 { appliedMessage = nil } })) {
            Button("حسناً", role: .cancel) {}
        } message: {
            Text(appliedMessage ?? "")
        }
        .tint(JorahColor.tint)
    }

    private func apply(_ insight: BehaviorInsight) {
        agent.apply(insight, home: home, monitor: monitor, caregivers: caregivers)
        appliedMessage = insight.actionTitle.map { "\($0): طُبّق التعديل وسيظهر أثره في الجدول فوراً." }
    }
}

// MARK: - الترويسة والاتجاه

/// بطاقة الوكيل: أيقونته، وما حلّله، وتذكير بالخصوصية.
private struct AgentHeaderCard: View {
    let report: InsightsReport

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(JorahColor.primary)
                Image(systemName: "brain.head.profile")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                Image(systemName: "sparkles")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.warning)
                    .offset(x: -18, y: -18)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text("درستُ آخر \(report.periodDays) يوماً")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text(summaryText)
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }

    private var summaryText: String {
        var parts = ["\(report.dosesAnalyzed) جرعة"]
        if report.exitsCount > 0 { parts.append("\(report.exitsCount) خروج من النطاق") }
        let insightsText = report.insights.isEmpty ? "ولا توجد أنماط تستدعي الانتباه الآن." : "ووجدت \(report.insights.count) أنماط تستحق النظر."
        return "حلّلت " + parts.joined(separator: " و") + " " + insightsText
    }
}

/// مقارنة الالتزام بين الأسبوع الحالي والسابق.
private struct AdherenceTrendCard: View {
    let last7: Double?
    let previous7: Double?

    var body: some View {
        HStack(spacing: 12) {
            TrendTile(title: "هذا الأسبوع", value: last7, tint: JorahColor.success)
            TrendTile(title: "الأسبوع الماضي", value: previous7, tint: JorahColor.appointment)
            if let last7, let previous7 {
                let delta = Int(((last7 - previous7) * 100).rounded())
                VStack(spacing: 4) {
                    Image(systemName: delta >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(delta >= 0 ? JorahColor.success : JorahColor.alert)
                    Text("\(delta >= 0 ? "+" : "")\(delta)٪")
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("التغير")
                        .font(.caption2)
                        .foregroundStyle(JorahColor.textSecondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

private struct TrendTile: View {
    let title: LocalizedStringKey
    let value: Double?
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value.map { "\(Int(($0 * 100).rounded()))٪" } ?? "—")
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(title)
                .font(.caption2)
                .foregroundStyle(JorahColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 64)
        .background(tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - الأنماط

private struct InsightsSection: View {
    let insights: [BehaviorInsight]
    let agent: InsightsAgent
    let onApply: (BehaviorInsight) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "waveform.path.ecg.rectangle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.warning)
                    .frame(width: 28, height: 28)
                    .background(JorahColor.warning.opacity(0.14), in: Circle())
                Text("الأنماط المكتشفة")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                if !insights.isEmpty {
                    Text("\(insights.count)")
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.warning)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(JorahColor.warning.opacity(0.14), in: Capsule())
                }
            }

            if insights.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title2)
                        .foregroundStyle(JorahColor.success)
                    Text("لا أنماط تستدعي الانتباه")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text("سأواصل المتابعة وأنبّهك عند ظهور تأخر متكرر أو خروج غير معتاد.")
                        .font(.footnote)
                        .foregroundStyle(JorahColor.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            } else {
                ForEach(insights) { insight in
                    InsightCard(insight: insight, onApply: { onApply(insight) }, onDismiss: { agent.dismiss(insight) })
                }
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

/// بطاقة نمط واحد: الملاحظة، التفسير، الاقتراح، وزر الاعتماد أو الإخفاء.
private struct InsightCard: View {
    let insight: BehaviorInsight
    let onApply: () -> Void
    let onDismiss: () -> Void

    private var tint: Color {
        switch insight.severity {
        case .urgent: JorahColor.alert
        case .attention: JorahColor.warning
        case .info: JorahColor.appointment
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: insight.symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(tint, in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(insight.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(insight.detail)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .font(.caption)
                    .foregroundStyle(JorahColor.warning)
                    .padding(.top, 2)
                Text(insight.suggestion)
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                if let actionTitle = insight.actionTitle {
                    Button {
                        onApply()
                    } label: {
                        Label(actionTitle, systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(JorahColor.success, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.pressable)
                }
                Button {
                    onDismiss()
                } label: {
                    Text(insight.actionTitle == nil ? "اطّلعت" : "لاحقاً")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.textSecondary)
                        .frame(width: insight.actionTitle == nil ? nil : 90)
                        .frame(maxWidth: insight.actionTitle == nil ? .infinity : nil)
                        .frame(height: 40)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.pressable)
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(tint.opacity(0.35), lineWidth: 1))
    }
}

// MARK: - النصائح

private struct TipsSection: View {
    let tips: [CareTip]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "heart.text.square.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.success)
                    .frame(width: 28, height: 28)
                    .background(JorahColor.success.opacity(0.14), in: Circle())
                Text("نصائح اليوم لمقدم الرعاية")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
            }

            ForEach(tips) { tip in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: tip.symbolName)
                        .font(.headline)
                        .foregroundStyle(JorahColor.success)
                        .frame(width: 40, height: 40)
                        .background(JorahColor.success.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(tip.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(JorahColor.textPrimary)
                            Text(tip.category)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(JorahColor.success)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(JorahColor.success.opacity(0.12), in: Capsule())
                        }
                        Text(tip.text)
                            .font(.footnote)
                            .foregroundStyle(JorahColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            Text("تتبدل النصائح يومياً، وتُختار أولاً ما يناسب الأنماط المكتشفة.")
                .font(.caption)
                .foregroundStyle(JorahColor.textSecondary)
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

#Preview {
    let defaults = UserDefaults(suiteName: "preview-insights") ?? .standard
    NavigationStack {
        InsightsView(
            agent: InsightsAgent(defaults: defaults),
            home: HomeModel(items: ReminderItem.sampleItems()),
            monitor: SafeZoneMonitor(defaults: defaults),
            caregivers: CaregiverModel(defaults: defaults),
            profile: MedicalProfile(name: "أحمد", ageGroup: .over60, isAlzheimerModeEnabled: true)
        )
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}
