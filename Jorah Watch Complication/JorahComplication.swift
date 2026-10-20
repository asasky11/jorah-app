import SwiftUI
import WidgetKit

/// تعقيد وجه الساعة: الجرعة التالية ووقتها، من آخر لقطة حفظها تطبيق الساعة في حاوية App Group.
@main
struct JorahComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "JorahNextDose", provider: NextDoseProvider()) { entry in
            NextDoseComplicationView(entry: entry)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("الجرعة التالية")
        .description("اسم الدواء التالي ووقته.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner])
    }
}

struct NextDoseEntry: TimelineEntry {
    let date: Date
    let dose: WatchDose?
    /// عدد الجرعات المعلّقة الباقية في يوم `date`.
    let remainingToday: Int
}

struct NextDoseProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextDoseEntry {
        NextDoseEntry(
            date: .now,
            dose: WatchDose(id: UUID(), title: "ميتفورمين", detail: "قرص واحد", time: .now.addingTimeInterval(1800), status: .pending, isCritical: false),
            remainingToday: 2
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (NextDoseEntry) -> Void) {
        let snapshot = WatchSnapshot.loadShared()
        completion(snapshot.map { entry(at: .now, from: $0) } ?? placeholder(in: context))
    }

    /// مدخل لكل جرعة قادمة خلال ٢٤ ساعة: بعد كل موعد بدقيقة ينتقل التعقيد إلى ما يليه.
    func getTimeline(in context: Context, completion: @escaping (Timeline<NextDoseEntry>) -> Void) {
        let now = Date.now
        guard let snapshot = WatchSnapshot.loadShared() else {
            completion(Timeline(entries: [NextDoseEntry(date: now, dose: nil, remainingToday: 0)], policy: .after(now.addingTimeInterval(3600))))
            return
        }
        let horizon = now.addingTimeInterval(24 * 60 * 60)
        let changeDates = snapshot.doses
            .filter { $0.status == .pending && $0.time > now && $0.time < horizon }
            .map { $0.time.addingTimeInterval(60) }
        var entries = [entry(at: now, from: snapshot)]
        entries += changeDates.map { entry(at: $0, from: snapshot) }
        // الجرعة المتأخرة تبقى ظاهرة ساعتين؛ بعدها يُعاد الحساب حتى تختفي.
        let refresh = min(changeDates.last ?? now, now.addingTimeInterval(6 * 60 * 60)).addingTimeInterval(2 * 60 * 60)
        completion(Timeline(entries: entries, policy: .after(refresh)))
    }

    private func entry(at date: Date, from snapshot: WatchSnapshot) -> NextDoseEntry {
        let remaining = snapshot.doses(onDayOf: date).filter { $0.status == .pending && $0.time >= date.addingTimeInterval(-2 * 60 * 60) }.count
        return NextDoseEntry(date: date, dose: snapshot.nextDue(at: date), remainingToday: remaining)
    }
}

struct NextDoseComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NextDoseEntry

    var body: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        case .accessoryCorner: corner
        default: circular
        }
    }

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: entry.dose == nil ? "checkmark" : "pills.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .widgetAccentable()
                if let dose = entry.dose {
                    Text(dose.time.formatted(Date.FormatStyle().hour(.defaultDigits(amPM: .omitted)).minute().locale(Locale(identifier: "ar"))))
                        .font(.system(size: 12, weight: .semibold))
                        .minimumScaleFactor(0.6)
                }
            }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            Label("جرعة", systemImage: "pills.fill")
                .font(.caption2)
                .widgetAccentable()
            if let dose = entry.dose {
                Text(dose.title)
                    .font(.headline)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(dose.time.watchTimeText)
                    if entry.remainingToday > 1 {
                        Text("· باقي \(entry.remainingToday)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                Text("لا جرعات معلّقة")
                    .font(.headline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inline: some View {
        Group {
            if let dose = entry.dose {
                Text("\(Image(systemName: "pills.fill")) \(dose.title) \(dose.time.watchTimeText)")
            } else {
                Text("\(Image(systemName: "checkmark")) لا جرعات معلّقة")
            }
        }
    }

    private var corner: some View {
        Image(systemName: "pills.fill")
            .font(.title3)
            .widgetAccentable()
            .widgetLabel {
                if let dose = entry.dose {
                    Text(dose.time.watchTimeText)
                } else {
                    Text("لا جرعات")
                }
            }
    }
}
