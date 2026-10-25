import SwiftUI

/// بطاقة دواء في جدول اليوم: أيقونة الحالة، الاسم والجرعة، الوقت وحالته النسبية،
/// وأزرار سريعة (تم/تأجيل) تظهر فقط للجرعة المعلّقة التي حان وقتها أو فات؛ القادمة تُعرض للعلم فقط.
struct MedicationCard: View {
    let item: ReminderItem
    let model: HomeModel
    /// عرض الأزرار السريعة داخل البطاقة (جدول اليوم)؛ تُخفى في السياقات الضيقة.
    var showsQuickActions = true

    var body: some View {
        TimelineView(.everyMinute) { context in
            MedicationCardContent(item: item, model: model, now: context.date, showsQuickActions: showsQuickActions)
        }
    }
}

private struct MedicationCardContent: View {
    let item: ReminderItem
    let model: HomeModel
    let now: Date
    let showsQuickActions: Bool

    @State private var sheetStep: DoseActionsSheet.Step?

    private static let overdueGrace: TimeInterval = 15 * 60

    private var isActionable: Bool {
        showsQuickActions && item.isActionable(at: now)
    }

    private var statusLine: (text: String, tint: Color)? {
        switch item.status {
        case .taken:
            if let completedAt = item.completedAt {
                let delay = Int(completedAt.timeIntervalSince(item.time) / 60)
                if delay > 15 { return ("أُخذت متأخرة \(delay) د", JorahColor.warning) }
                return ("أُخذت في وقتها", JorahColor.success)
            }
            return ("تم التناول", JorahColor.success)
        case .skipped:
            if let reason = item.skipReason, reason.replacesStatusTitle {
                return (reason.title, reason == .stoppedByDoctor ? JorahColor.alert : JorahColor.textSecondary)
            }
            return ("تم التخطي", JorahColor.textSecondary)
        case .pending:
            let delta = item.time.timeIntervalSince(now)
            if delta < -Self.overdueGrace {
                let minutes = Int(-delta / 60)
                return (minutes < 60 ? "متأخرة \(minutes) د" : "متأخرة \(minutes / 60) س", JorahColor.alert)
            }
            if item.isActionable(at: now) { return ("حان وقتها الآن", JorahColor.success) }
            if delta < 60 * 60 { return ("القادمة • بعد \(max(1, Int(delta / 60))) د", JorahColor.warning) }
            return ("القادمة", JorahColor.textSecondary)
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                StatusBadge(status: item.status, isCritical: item.isCritical, skipReason: item.skipReason)

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(JorahColor.textPrimary)
                        .lineLimit(1)
                    if !item.detail.isEmpty {
                        Text(item.detail)
                            .font(.caption)
                            .foregroundStyle(JorahColor.textSecondary)
                            .lineLimit(1)
                    }
                    if let statusLine {
                        Text(statusLine.text)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(statusLine.tint)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(item.time, format: .dateTime.hour().minute())
                        .font(.callout.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(JorahColor.textPrimary)
                    if item.snoozeCount > 0 {
                        Label("\(item.snoozeCount)", systemImage: "clock.arrow.circlepath")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(JorahColor.warning)
                            .accessibilityLabel("أُجِّلت \(item.snoozeCount) مرات")
                    } else {
                        Image(systemName: item.period.symbolName)
                            .font(.caption)
                            .foregroundStyle(JorahColor.warning)
                            .accessibilityLabel(item.period.title)
                    }
                }
            }

            if isActionable {
                HStack(spacing: 8) {
                    InlineAction(title: "أخذت الدواء", symbolName: "checkmark", tint: JorahColor.success, prominent: true) {
                        model.markTaken(item.id)
                    }
                    InlineAction(title: "تأجيل", symbolName: "clock.arrow.circlepath", tint: JorahColor.warning, prominent: false) {
                        sheetStep = .snooze
                    }
                    InlineAction(title: "خيارات", symbolName: "ellipsis.circle", tint: JorahColor.textPrimary, prominent: false) {
                        sheetStep = .main
                    }
                    .accessibilityHint("تخطّي هذه الجرعة، نفد المخزون، أوقفت الدواء بأمر الطبيب")
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .sheet(item: $sheetStep) { step in
            DoseActionsSheet(item: item, model: model, initialStep: step)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 16)
        .opacity(item.status == .pending ? 1 : 0.75)
        .animation(.spring(duration: 0.3), value: isActionable)
        .contextMenu {
            if item.isUpcoming(at: now) {
                Button("القادمة • \(item.time.formatted(date: .omitted, time: .shortened))", systemImage: "clock.badge") {}
                    .disabled(true)
            } else if item.status == .pending {
                Button("تم التناول", systemImage: "checkmark.circle") {
                    model.markTaken(item.id)
                }
                ForEach(SnoozeOption.allCases) { option in
                    Button("تأجيل \(option.title)", systemImage: "clock.arrow.circlepath") {
                        model.snooze(item.id, minutes: option.minutes)
                    }
                }
                Button("تخطي", systemImage: "xmark.circle", role: .destructive) {
                    model.skip(item.id)
                }
                Divider()
                Button("نفد المخزون", systemImage: "shippingbox") {
                    model.reportOutOfStock(item.id)
                }
                Button("أوقفت الدواء بأمر الطبيب", systemImage: "hand.raised", role: .destructive) {
                    sheetStep = .stop
                }
            } else if item.status == .taken {
                Button("تراجع عن التناول", systemImage: "arrow.uturn.backward") {
                    model.markPending(item.id)
                }
            } else {
                Button("إعادة إلى الانتظار", systemImage: "arrow.uturn.backward") {
                    model.markPending(item.id)
                }
            }
        }
    }
}

/// زر صغير داخل البطاقة بارتفاع 40.
private struct InlineAction: View {
    let title: LocalizedStringKey
    let symbolName: String
    let tint: Color
    let prominent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            InlineActionLabel(title: title, symbolName: symbolName, tint: tint, prominent: prominent)
        }
        .buttonStyle(.pressable)
    }
}

private struct InlineActionLabel: View {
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


/// مؤشر حالة الجرعة: تم ✅ / في الانتظار ⏳ / تم التخطي.
struct StatusBadge: View {
    let status: DoseStatus
    let isCritical: Bool
    var skipReason: SkipReason? = nil

    var body: some View {
        Image(systemName: symbolName)
            .font(.headline)
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(tint, in: Circle())
            .accessibilityLabel(label)
    }

    private var symbolName: String {
        switch status {
        case .pending: "hourglass"
        case .taken: "checkmark"
        case .skipped: skipReason?.symbolName ?? "xmark"
        }
    }

    private var tint: Color {
        switch status {
        case .pending: isCritical ? JorahColor.alert : JorahColor.primary
        case .taken: JorahColor.success
        case .skipped: skipReason == .stoppedByDoctor ? JorahColor.alert : JorahColor.textSecondary
        }
    }

    private var label: String {
        switch status {
        case .pending: "لم يحن بعد"
        case .taken: "تم التناول"
        case .skipped: skipReason?.replacesStatusTitle == true ? (skipReason?.title ?? "تم التخطي") : "تم التخطي"
        }
    }
}

/// بطاقة موعد طبي بلون مميز، مع زر الموقع وزر التنبيه كأيقونات فقط.
struct AppointmentCard: View {
    let item: ReminderItem
    /// النقر على البطاقة يفتح شاشة تفاصيل الموعد.
    let onOpen: () -> Void

    @Environment(\.openInMaps) private var openInMaps
    @State private var isReminderEnabled = true

    private let calendar = Calendar.current

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 2)
                .fill(JorahColor.appointment)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .lineLimit(1)
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Image(systemName: "clock")
                    Text(item.time, format: .dateTime.hour().minute())
                        .monospacedDigit()
                    if !calendar.isDateInToday(item.time) {
                        Text("•")
                        Text(item.time, format: .dateTime.weekday(.wide).day().month())
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(JorahColor.appointment)
                .lineLimit(1)
            }

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                IconButton(
                    symbolName: isReminderEnabled ? "bell.fill" : "bell.slash",
                    label: isReminderEnabled ? "إيقاف تنبيه الموعد" : "تفعيل تنبيه الموعد",
                    tint: isReminderEnabled ? JorahColor.warning : JorahColor.textSecondary
                ) {
                    isReminderEnabled.toggle()
                }
                if let location = item.location {
                    IconButton(symbolName: "map.fill", label: "فتح موقع العيادة", tint: JorahColor.appointment) {
                        openMaps(for: location)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: JorahMetrics.timelineCardHeight)
        .glassCard(cornerRadius: 16)
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture { onOpen() }
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("يفتح تفاصيل الموعد")
    }

    /// يعرض اختيار خرائط Apple أو Google ثم يفتح موقع العيادة.
    private func openMaps(for location: String) {
        openInMaps(.show(location))
    }
}

/// زر أيقونة بمساحة لمس 44×44 نقطة وأيقونة فعلية بحجم 22.
struct IconButton: View {
    let symbolName: String
    let label: LocalizedStringKey
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            Image(systemName: symbolName)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: JorahMetrics.minTouchTarget, height: JorahMetrics.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
    }
}

#Preview {
    let model = HomeModel(items: ReminderItem.sampleItems())
    VStack(spacing: 12) {
        ForEach(model.dayMedications) { item in
            MedicationCard(item: item, model: model)
        }
        ForEach(model.dayAppointments) { item in
            AppointmentCard(item: item, onOpen: {})
        }
    }
    .padding()
    .environment(\.layoutDirection, .rightToLeft)
    .environment(\.locale, Locale(identifier: "ar"))
    .background(JorahColor.background)
}
