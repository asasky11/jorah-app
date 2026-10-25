import SwiftUI

/// ألوان «جرعة» على الساعة (من `JorahColor` في الآيفون).
enum WatchColor {
    static let success = Color(red: 0x2D / 255, green: 0x8A / 255, blue: 0x6B / 255)
    static let warning = Color(red: 0xD9 / 255, green: 0x9B / 255, blue: 0x26 / 255)
    static let alert = Color(red: 0xD9 / 255, green: 0x53 / 255, blue: 0x4F / 255)
}

/// الشاشة الرئيسية: بطاقة الجرعة التالية بأزرارها، ثم جرعات اليوم.
struct DoseListView: View {
    let store: WatchStore

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                content(now: context.date)
            }
            .navigationTitle("جرعة")
        }
        .onAppear { store.requestRefresh() }
        .animation(.easeInOut(duration: 0.25), value: store.confirmation)
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if let snapshot = store.snapshot {
            let today = snapshot.doses(onDayOf: now)
            List {
                if let confirmation = store.confirmation {
                    Section {
                        ConfirmationRow(confirmation: confirmation)
                    }
                } else if let next = snapshot.nextDue(at: now) {
                    Section {
                        NextDoseCard(dose: next, now: now, store: store)
                    }
                } else {
                    Section {
                        Label("لا جرعات معلّقة الآن", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(WatchColor.success)
                    }
                }
                if !today.isEmpty {
                    Section("جرعات اليوم") {
                        ForEach(today) { dose in
                            DoseRow(dose: dose, now: now)
                        }
                    }
                }
            }
        } else {
            ContentUnavailableView(
                "افتح جرعة على الآيفون",
                systemImage: "iphone.and.arrow.forward",
                description: Text("تظهر جرعاتك هنا بعد أول مزامنة مع تطبيق الآيفون.")
            )
        }
    }
}

/// الجرعة التالية: الاسم والوقت، وأزرار أخذتها / تأجيل / تخطٍّ عند حلول موعدها؛ قبله تُعرض للعلم فقط.
struct NextDoseCard: View {
    let dose: WatchDose
    let now: Date
    let store: WatchStore

    /// لا إجراء قبل حلول الموعد (مثل `ReminderItem.isActionable` في الآيفون)؛ المتأخرة تبقى قابلة للتأكيد.
    private var isOverdue: Bool { dose.time <= now }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(isOverdue ? "حان وقت الجرعة" : "الجرعة القادمة", systemImage: "pills.fill")
                .font(.caption2)
                .foregroundStyle(isOverdue ? WatchColor.warning : .secondary)
            Text(dose.title)
                .font(.headline)
                .lineLimit(2)
            if !dose.detail.isEmpty {
                Text(dose.detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Text("\(dose.time.watchTimeText) · \(dose.time.watchRelativeText(to: now))")
            .font(.caption)
            .foregroundStyle(isOverdue ? WatchColor.warning : .primary)

            if isOverdue {
                actions
            } else {
                Label("القادمة • تُؤكَّد عند حلول موعدها", systemImage: "clock.badge")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
        }
        .buttonStyle(.bordered)
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var actions: some View {
        Button {
            store.markTaken(dose)
        } label: {
            Label("أخذتها", systemImage: "checkmark.circle.fill")
                .frame(maxWidth: .infinity)
        }
        .tint(WatchColor.success)
        .padding(.top, 4)

        HStack {
            Button {
                store.snooze(dose)
            } label: {
                Label("١٥ د", systemImage: "clock.arrow.circlepath")
            }
            .tint(WatchColor.warning)
            .accessibilityLabel("تأجيل ١٥ دقيقة")

            Button(role: .destructive) {
                store.skip(dose)
            } label: {
                Label("تخطٍّ", systemImage: "xmark")
            }
        }
        .font(.caption)
    }
}

/// تأكيد قصير بعد الضغط على زر: «سُجّلت الجرعة» أو «أُجّلت» أو «تخطّيتها».
struct ConfirmationRow: View {
    let confirmation: WatchStore.Confirmation

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(color)
            Text(message)
                .font(.headline)
                .multilineTextAlignment(.center)
            Text(confirmation.doseTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private var message: String {
        switch confirmation.kind {
        case .taken: "سُجّلت الجرعة"
        case .snooze: confirmation.minutes == 60 ? "أُجّلت ساعة" : "أُجّلت ١٥ دقيقة"
        case .skip: "تخطّيت الجرعة"
        }
    }

    private var symbol: String {
        switch confirmation.kind {
        case .taken: "checkmark.circle.fill"
        case .snooze: "clock.arrow.circlepath"
        case .skip: "xmark.circle"
        }
    }

    private var color: Color {
        switch confirmation.kind {
        case .taken: WatchColor.success
        case .snooze: WatchColor.warning
        case .skip: .secondary
        }
    }
}

/// سطر جرعة في قائمة اليوم مع حالتها.
struct DoseRow: View {
    let dose: WatchDose
    let now: Date

    var body: some View {
        HStack {
            Image(systemName: symbol)
                .foregroundStyle(color)
            VStack(alignment: .leading) {
                Text(dose.title)
                    .font(.footnote)
                    .lineLimit(1)
                Text(dose.time.watchTimeText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(statusText)
    }

    private var symbol: String {
        switch dose.status {
        case .taken: "checkmark.circle.fill"
        case .skipped: "xmark.circle"
        case .pending: dose.time < now ? "exclamationmark.circle.fill" : "circle"
        }
    }

    private var color: Color {
        switch dose.status {
        case .taken: WatchColor.success
        case .skipped: .secondary
        case .pending: dose.time < now ? WatchColor.warning : .secondary
        }
    }

    private var statusText: String {
        switch dose.status {
        case .taken: "مأخوذة"
        case .skipped: "متخطاة"
        case .pending: dose.time < now ? "متأخرة" : "قادمة"
        }
    }
}
