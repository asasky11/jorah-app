import SwiftUI

/// شاشة التنبيهات والإشعارات: الجرعات الفائتة والمستحقة الآن مع إجراءات سريعة،
/// تنبيهات نفاد المخزون، أحداث اليوم المتبقية، ومواعيد الأسبوع القادم.
struct AlertsView: View {
    let model: HomeModel
    let agent: InsightsAgent

    @State private var openedAppointmentID: ReminderItem.ID?
    @State private var openedMedicationName: String?
    @Environment(SFDAAlertService.self) private var sfdaAlerts: SFDAAlertService?

    var body: some View {
        // يُعاد التصنيف كل دقيقة لأن «فائت» و«مستحق الآن» يعتمدان على الوقت.
        TimelineView(.everyMinute) { context in
            let feed = model.alertFeed(now: context.date)

            ZStack {
                AmbientBackground()

                ScrollView {
                    VStack(spacing: JorahMetrics.cardSpacing) {
                        AlertsSummaryCard(feed: feed)

                        if !agent.messages.isEmpty {
                            AlertSection(title: "من مساعد الرعاية الذكي", symbolName: "brain.head.profile", tint: JorahColor.warning, count: agent.messages.count) {
                                ForEach(agent.messages.prefix(6)) { message in
                                    AgentMessageRow(message: message)
                                }
                            }
                        }

                        if feed.isEmpty && agent.messages.isEmpty {
                            EmptyAlertsCard()
                        }

                        if !feed.overdue.isEmpty {
                            AlertSection(title: "جرعات فائتة", symbolName: "exclamationmark.triangle.fill", tint: JorahColor.alert, count: feed.overdue.count) {
                                ForEach(feed.overdue) { item in
                                    DoseAlertRow(item: item, model: model, tint: JorahColor.alert, badge: "فائتة")
                                }
                            }
                        }

                        if !feed.dueNow.isEmpty {
                            AlertSection(title: "مستحقة الآن", symbolName: "alarm.fill", tint: JorahColor.warning, count: feed.dueNow.count) {
                                ForEach(feed.dueNow) { item in
                                    DoseAlertRow(item: item, model: model, tint: JorahColor.warning, badge: "الآن")
                                }
                            }
                        }

                        if !feed.lowStock.isEmpty {
                            AlertSection(title: "المخزون", symbolName: "shippingbox.fill", tint: JorahColor.alert, count: feed.lowStock.count) {
                                ForEach(feed.lowStock) { info in
                                    LowStockRow(info: info) { openedMedicationName = info.name }
                                }
                            }
                        }

                        if !feed.laterToday.isEmpty {
                            AlertSection(title: "لاحقاً اليوم", symbolName: "clock.fill", tint: JorahColor.appointment, count: feed.laterToday.count) {
                                ForEach(feed.laterToday) { item in
                                    UpcomingRow(item: item, showsDate: false) {
                                        if item.type == .appointment { openedAppointmentID = item.id }
                                    }
                                }
                            }
                        }

                        if !feed.upcomingAppointments.isEmpty {
                            AlertSection(title: "مواعيد الأسبوع القادم", symbolName: "calendar.badge.clock", tint: JorahColor.appointment, count: feed.upcomingAppointments.count) {
                                ForEach(feed.upcomingAppointments) { item in
                                    UpcomingRow(item: item, showsDate: true) { openedAppointmentID = item.id }
                                }
                            }
                        }

                        if let sfdaAlerts, !sfdaAlerts.alerts.isEmpty {
                            let prioritized = sfdaAlerts.prioritized(for: model.medications.map(\.name))
                            let hasMatch = prioritized.contains { !$0.matched.isEmpty }
                            AlertSection(title: "تحذيرات هيئة الغذاء والدواء", symbolName: "checkmark.shield.fill", tint: hasMatch ? JorahColor.alert : JorahColor.primary, count: sfdaAlerts.alerts.count) {
                                ForEach(prioritized.prefix(6), id: \.alert.id) { pair in
                                    SFDAAlertRow(alert: pair.alert, matched: pair.matched)
                                }
                                SFDASourceRow(fetchedAt: sfdaAlerts.fetchedAt, lastError: sfdaAlerts.lastError)
                            }
                        }
                    }
                    .padding(.horizontal, JorahMetrics.screenMargin)
                    .padding(.vertical, 8)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                    .animation(.spring(duration: 0.35), value: feed)
                }
                .scrollIndicators(.hidden)
            }
        }
        .navigationTitle("التنبيهات والإشعارات")
        .toolbarTitleDisplayMode(.inline)
        .onAppear { agent.markMessagesViewed() }
        .navigationDestination(item: $openedAppointmentID) { id in
            AppointmentDetailsView(model: model, itemID: id)
        }
        .navigationDestination(item: $openedMedicationName) { name in
            MedicationDetailsView(model: model, medicationName: name)
        }
        .tint(JorahColor.tint)
    }
}

// MARK: - الملخص

/// بطاقة علوية تلخّص عدد التنبيهات العاجلة.
private struct AlertsSummaryCard: View {
    let feed: AlertFeed

    private var tint: Color {
        feed.urgentCount > 0 ? JorahColor.alert : (feed.dueNow.isEmpty ? JorahColor.success : JorahColor.warning)
    }

    private var message: String {
        if feed.urgentCount > 0 {
            return "\(feed.overdue.count) جرعة فائتة و\(feed.lowStock.count) دواء يحتاج تعبئة."
        }
        if !feed.dueNow.isEmpty { return "لديك \(feed.dueNow.count) جرعة حان وقتها الآن." }
        return "لا توجد تنبيهات عاجلة. كل شيء في وقته."
    }

    var body: some View {
        HStack(spacing: 14) {
            // شعار التطبيق مع شارة جرس ملوّنة بحالة التنبيهات.
            AppLogoView(size: 52)
                .overlay(alignment: .bottomLeading) {
                    Image(systemName: feed.urgentCount > 0 ? "bell.badge.fill" : "bell.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(tint, in: Circle())
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                        .offset(x: -5, y: 5)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(feed.urgentCount > 0 ? "تنبيهات عاجلة" : "أنت على المسار الصحيح")
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Text(message)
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

private struct EmptyAlertsCard: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 40))
                .foregroundStyle(JorahColor.success)
            Text("لا توجد تنبيهات")
                .font(.headline)
                .foregroundStyle(JorahColor.textPrimary)
            Text("ستظهر هنا الجرعات الفائتة والمستحقة، وتنبيهات المخزون، والمواعيد القادمة.")
                .font(.footnote)
                .foregroundStyle(JorahColor.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .glassCard()
    }
}

/// قسم تنبيهات بترويسة ملونة وعدّاد.
private struct AlertSection<Content: View>: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let count: Int
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(tint.opacity(0.14), in: Circle())
                Text(title)
                    .font(.headline)
                    .foregroundStyle(JorahColor.textPrimary)
                Spacer()
                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.14), in: Capsule())
            }
            VStack(spacing: 10) {
                content
            }
        }
        .padding(JorahMetrics.cardPadding)
        .glassCard()
    }
}

// MARK: - الصفوف

/// جرعة فائتة أو مستحقة الآن مع أزرار: تم، تأجيل، تخطي.
private struct DoseAlertRow: View {
    let item: ReminderItem
    let model: HomeModel
    let tint: Color
    let badge: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                PillVisual(
                    shape: model.medicationInfo(named: item.title)?.shape ?? .round,
                    color: model.medicationInfo(named: item.title)?.color ?? .white,
                    size: 34
                )
                .frame(width: 44, height: 44)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(item.detail)
                        .font(.caption)
                        .foregroundStyle(JorahColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(item.time, format: .dateTime.hour().minute())
                        .font(.callout.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(badge)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(tint)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(tint.opacity(0.14), in: Capsule())
                }
            }

            HStack(spacing: 8) {
                QuickAction(title: "تم التناول", symbolName: "checkmark", tint: JorahColor.success, prominent: true) {
                    model.markTaken(item.id)
                }
                Menu {
                    ForEach(SnoozeOption.allCases) { option in
                        Button("تأجيل \(option.title)", systemImage: "clock.arrow.circlepath") {
                            model.snooze(item.id, minutes: option.minutes)
                        }
                    }
                } label: {
                    QuickActionLabel(title: "تأجيل", symbolName: "clock.arrow.circlepath", tint: JorahColor.warning, prominent: false)
                }
                .buttonStyle(.pressable)

                QuickAction(title: "تخطي", symbolName: "xmark", tint: JorahColor.textSecondary, prominent: false) {
                    model.skip(item.id)
                }
            }
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(tint.opacity(0.35), lineWidth: 1)
        )
    }
}

private struct QuickAction: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let prominent: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            QuickActionLabel(title: title, symbolName: symbolName, tint: tint, prominent: prominent)
        }

        .buttonStyle(.pressable)
    }
}

/// رسالة من المساعد الذكي: ملاحظة، أو تعديل أُجري، أو ملخص حالة.
private struct AgentMessageRow: View {
    let message: AgentMessage

    private var tint: Color {
        switch message.kind {
        case .insight: JorahColor.warning
        case .change: JorahColor.success
        case .status: JorahColor.appointment
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: message.symbolName)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(tint, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(message.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                Text(message.body)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(message.date, format: .dateTime.weekday(.abbreviated).hour().minute())
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary.opacity(0.8))
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// تحذير رسمي من هيئة الغذاء والدواء، مع وسم الدواء المطابق إن وُجد؛ يفتح الصفحة الرسمية.
private struct SFDAAlertRow: View {
    let alert: SFDAAlert
    let matched: [String]

    @Environment(\.openURL) private var openURL

    private var tint: Color {
        if !matched.isEmpty { return JorahColor.alert }
        return alert.section == .drug ? JorahColor.warning : JorahColor.primary
    }

    var body: some View {
        Button { openURL(alert.url) } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: alert.section.symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(tint, in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    if !matched.isEmpty {
                        Text("يخصّ \(matched.joined(separator: "، "))")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(JorahColor.alert)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(JorahColor.alert.opacity(0.14), in: Capsule())
                    }
                    Text(alert.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let summary = alert.summary {
                        Text(summary)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .lineLimit(3)
                    }
                    Text("\(alert.source.title) · \(alert.section.title) · \(alert.date)")
                        .font(.caption2)
                        .foregroundStyle(JorahColor.textSecondary.opacity(0.8))
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.forward.app")
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

/// سطر المرجع الرسمي وآخر تحديث.
private struct SFDASourceRow: View {
    let fetchedAt: Date?
    let lastError: String?

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button { openURL(SFDAAlertParser.sourceURLs[.warnings]!) } label: {
                HStack(spacing: 6) {
                    Image(systemName: "link")
                        .font(.caption)
                    Text("المرجع الرسمي: الهيئة العامة للغذاء والدواء (sfda.gov.sa)" + (fetchedAt.map { " · حُدّث " + $0.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ar"))) } ?? ""))
                        .font(.caption.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(JorahColor.tint)
            }
            .buttonStyle(.pressable)
            if let lastError {
                Text(lastError)
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
            }
        }
    }
}

/// تنبيه نفاد مخزون دواء.
private struct LowStockRow: View {
    let info: MedicationInfo
    let onOpen: () -> Void

    var body: some View {
        Button {
            onOpen()
        } label: {
            HStack(spacing: 12) {
                PillVisual(shape: info.shape, color: info.color, size: 34)
                    .frame(width: 44, height: 44)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(info.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    Text(info.isOutOfStock ? "نفدت العلبة، أعد التعبئة الآن" : "تبقّى \(info.remainingCount) \(info.dosageForm.packageUnit) فقط")
                        .font(.caption)
                        .foregroundStyle(JorahColor.alert)
                }
                Spacer()
                Image(systemName: "chevron.left")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(JorahColor.textSecondary)
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityHint("يفتح تفاصيل الدواء لإعادة التعبئة")
    }
}

/// حدث قادم (جرعة أو موعد) مع وقته وتاريخه إن لزم.
private struct UpcomingRow: View {
    let item: ReminderItem
    let showsDate: Bool
    let onOpen: () -> Void

    private static let dayStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).weekday(.wide).day().month(.wide)

    var body: some View {
        Button {
            onOpen()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.type.symbolName)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(item.type == .appointment ? JorahColor.appointment : JorahColor.success, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                    HStack(spacing: 4) {
                        if showsDate {
                            Text(item.time, format: Self.dayStyle)
                            Text("•")
                        }
                        Text(item.time, format: .dateTime.hour().minute())
                        if item.type == .appointment, let lead = item.reminderLeadTime {
                            Text("•")
                            Text("تنبيه قبل \(Text(Duration.seconds(lead), format: .units(allowed: [.days, .hours], width: .wide)))")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
                }
                Spacer()
                if item.type == .appointment {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(JorahColor.textSecondary)
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .disabled(item.type != .appointment)
    }
}

#Preview {
    NavigationStack {
        AlertsView(model: HomeModel(items: ReminderItem.sampleItems()), agent: InsightsAgent(defaults: UserDefaults(suiteName: "preview") ?? .standard))
    }
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .preferredColorScheme(.dark)
}

/// شكل زر الإجراء السريع، مشترك بين الزر العادي وقائمة التأجيل.
private struct QuickActionLabel: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let prominent: Bool

    var body: some View {
        Label(title, systemImage: symbolName)
            .font(.caption.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .foregroundStyle(prominent ? .white : tint)
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                prominent ? AnyShapeStyle(tint) : AnyShapeStyle(tint.opacity(0.14)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
    }
}
