import SwiftUI

/// بطاقة دواء في جدول اليوم: أيقونة الحالة، الاسم والجرعة، الوقت وفترة اليوم.
struct MedicationCard: View {
    let item: ReminderItem
    let model: HomeModel

    var body: some View {
        HStack(spacing: 12) {
            StatusBadge(status: item.status, isCritical: item.isCritical)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(JorahColor.textPrimary)
                    .lineLimit(1)
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 4) {
                Text(item.time, format: .dateTime.hour().minute())
                    .font(.callout.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.textPrimary)
                Image(systemName: item.period.symbolName)
                    .font(.caption)
                    .foregroundStyle(JorahColor.warning)
                    .accessibilityLabel(item.period.title)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: JorahMetrics.timelineCardHeight)
        .glassCard(cornerRadius: 16)
        .opacity(item.status == .pending ? 1 : 0.7)
        .contextMenu {
            if item.status == .pending {
                Button("تم التناول", systemImage: "checkmark.circle") {
                    model.markTaken(item.id)
                }
                Button("تأجيل ١٥ دقيقة", systemImage: "clock.arrow.circlepath") {
                    model.snooze(item.id)
                }
                Button("تخطي", systemImage: "xmark.circle", role: .destructive) {
                    model.skip(item.id)
                }
            }
        }
    }
}

/// مؤشر حالة الجرعة: تم ✅ / في الانتظار ⏳ / تم التخطي.
struct StatusBadge: View {
    let status: DoseStatus
    let isCritical: Bool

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
        case .skipped: "xmark"
        }
    }

    private var tint: Color {
        switch status {
        case .pending: isCritical ? JorahColor.alert : JorahColor.primary
        case .taken: JorahColor.success
        case .skipped: JorahColor.textSecondary
        }
    }

    private var label: String {
        switch status {
        case .pending: "لم يحن بعد"
        case .taken: "تم التناول"
        case .skipped: "تم التخطي"
        }
    }
}

/// بطاقة موعد طبي بلون مميز، مع زر الموقع وزر التنبيه كأيقونات فقط.
struct AppointmentCard: View {
    let item: ReminderItem
    /// النقر على البطاقة يفتح شاشة تفاصيل الموعد.
    let onOpen: () -> Void

    @Environment(\.openURL) private var openURL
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

    private func openMaps(for location: String) {
        guard let query = location.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "maps://?q=\(query)") else { return }
        openURL(url)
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
