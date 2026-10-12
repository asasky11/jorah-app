import SwiftUI

/// الترويسة العلوية: ترحيب مخصص، التاريخ الهجري والميلادي، وحلقة الإنجاز اليومي.
struct HomeHeaderView: View {
    let userName: String
    let date: Date
    let takenCount: Int
    let totalDoses: Int

    @Environment(\.locale) private var locale

    // نحدد التقويم صراحةً، ونُنسّق النص خارج SwiftUI لأن Text يستبدل التقويم الهجري بالميلادي.
    private static let hijriStyle = Date.FormatStyle(calendar: Calendar(identifier: .islamicUmmAlQura))
        .day().month(.wide).year()
    private static let gregorianStyle = Date.FormatStyle(calendar: Calendar(identifier: .gregorian))
        .day().month(.wide).year()

    /// «الأحد، ٢٣ ربيع الآخر ١٤٤٨ هـ | ١١ أكتوبر ٢٠٢٦ م»
    private var dateLine: String {
        let weekday = date.formatted(Date.FormatStyle(calendar: Calendar(identifier: .gregorian)).weekday(.wide).locale(locale))
        let hijri = date.formatted(Self.hijriStyle.locale(locale))
        let gregorian = date.formatted(Self.gregorianStyle.locale(locale))
        return "\(weekday)، \(hijri) | \(gregorian) م"
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("مرحباً، \(userName) 👋")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(JorahColor.textPrimary)

                Text(verbatim: dateLine)
                    .font(.footnote)
                    .foregroundStyle(JorahColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 8)

            DailyProgressRing(takenCount: takenCount, totalDoses: totalDoses)
        }
        .padding(.horizontal, JorahMetrics.screenMargin)
        .padding(.vertical, 8)
    }
}

/// حلقة تقدم تُظهر نسبة الالتزام بجرعات اليوم.
struct DailyProgressRing: View {
    let takenCount: Int
    let totalDoses: Int

    private var progress: Double {
        guard totalDoses > 0 else { return 0 }
        return Double(takenCount) / Double(totalDoses)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(JorahColor.success.opacity(0.18), lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(JorahColor.success, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(duration: 0.6), value: progress)
            VStack(spacing: 0) {
                Text("\(takenCount)/\(totalDoses)")
                    .font(.callout.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(JorahColor.textPrimary)
                Text("جرعات")
                    .font(.caption2)
                    .foregroundStyle(JorahColor.textSecondary)
            }
        }
        .frame(width: 60, height: 60)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("تناولت \(takenCount) من \(totalDoses) جرعات اليوم")
    }
}

#Preview {
    HomeHeaderView(userName: "عبدالله", date: .now, takenCount: 2, totalDoses: 3)
        .environment(\.layoutDirection, .rightToLeft)
        .environment(\.locale, Locale(identifier: "ar"))
        .background(JorahColor.background)
}
