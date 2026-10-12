import Foundation

/// قاعدة تكرار جرعات الدواء كما يختارها المستخدم في شاشة الإضافة.
enum RepeatRule: Equatable, Hashable {
    /// يوم واحد فقط (بكل أوقاته).
    case once
    /// كل يوم في الأوقات نفسها.
    case daily
    /// أيام محددة من الأسبوع (الأحد = 1 … السبت = 7).
    case weekdays(Set<Int>)
}

extension ReminderItem {
    /// يولّد جرعات الدواء الفعلية للأيام القادمة: جرعة لكل وقت من `times` في كل يوم تنطبق عليه القاعدة.
    ///
    /// عدد الأوقات هو عدد مرات الاستخدام في اليوم، وكل جرعة عنصر مستقل في الجدول
    /// حتى تظهر في التقويم ويُسجَّل تناولها على حدة.
    static func medicationOccurrences(
        title: String,
        detail: String,
        times: [Date],
        rule: RepeatRule,
        isCritical: Bool,
        horizonDays: Int = 14,
        calendar: Calendar = .current,
        now: Date = .now
    ) -> [ReminderItem] {
        let today = calendar.startOfDay(for: now)
        let dayOffsets: [Int]
        switch rule {
        case .once:
            dayOffsets = [0]
        case .daily:
            dayOffsets = Array(0..<horizonDays)
        case .weekdays(let weekdays):
            dayOffsets = (0..<horizonDays).filter { offset in
                guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return false }
                return weekdays.contains(calendar.component(.weekday, from: day))
            }
        }

        // ترتيب الأوقات داخل اليوم ثم تطبيق كل وقت على كل يوم.
        let dayTimes = times
            .map { calendar.dateComponents([.hour, .minute], from: $0) }
            .sorted { ($0.hour ?? 0, $0.minute ?? 0) < ($1.hour ?? 0, $1.minute ?? 0) }

        var occurrences: [ReminderItem] = []
        for offset in dayOffsets {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            for components in dayTimes {
                guard let time = calendar.date(bySettingHour: components.hour ?? 0, minute: components.minute ?? 0, second: 0, of: day) else { continue }
                occurrences.append(ReminderItem(title: title, detail: detail, time: time, type: .medication, isCritical: isCritical))
            }
        }
        return occurrences
    }

    /// أوقات افتراضية موزعة على اليوم بحسب عدد مرات الاستخدام (1 إلى 4).
    static func defaultDoseTimes(count: Int, calendar: Calendar = .current, now: Date = .now) -> [Date] {
        let hours: [Int]
        switch max(1, count) {
        case 1: hours = [8]
        case 2: hours = [8, 20]
        case 3: hours = [8, 14, 20]
        default: hours = [8, 12, 16, 20]
        }
        return hours.compactMap { calendar.date(bySettingHour: $0, minute: 0, second: 0, of: now) }
    }
}
