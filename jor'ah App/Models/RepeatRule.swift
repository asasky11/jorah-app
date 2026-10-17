import Foundation

/// قاعدة تكرار جرعات الدواء كما يختارها المستخدم في شاشة الإضافة.
enum RepeatRule: Equatable, Hashable {
    /// يوم واحد فقط (بكل أوقاته).
    case once
    /// كل يوم في الأوقات نفسها.
    case daily
    /// أيام محددة من الأسبوع (الأحد = 1 … السبت = 7).
    case weekdays(Set<Int>)

    /// الصيغة القابلة للحفظ مع بطاقة الدواء.
    func scheduleRepeat(calendar: Calendar = .current, now: Date = .now) -> ScheduleRepeat {
        switch self {
        case .once: .once(calendar.startOfDay(for: now))
        case .daily: .daily
        case .weekdays(let days): .weekdays(days)
        }
    }
}


extension ReminderItem {
    /// يولّد جرعات الدواء الفعلية للأيام القادمة: جرعة لكل وقت من `times` في كل يوم تنطبق عليه القاعدة.
    ///
    /// عدد الأوقات هو عدد مرات الاستخدام في اليوم، وكل جرعة عنصر مستقل في الجدول
    /// حتى تظهر في التقويم ويُسجَّل تناولها على حدة.
    ///
    /// الأوقات التي مضت اليوم بأكثر من ربع ساعة لا تُجدول (إضافة دواء مساءً لا تُنشئ جرعة صباحية «فائتة» فوراً)؛
    /// وفي قاعدة «مرة واحدة» إن كانت كل الأوقات قد مضت تُجدول للغد.
    static func medicationOccurrences(
        title: String,
        detail: String,
        times: [Date],
        rule: RepeatRule,
        isCritical: Bool,
        horizonDays: Int = MedicationSchedule.horizonDays,
        calendar: Calendar = .current,
        now: Date = .now
    ) -> [ReminderItem] {
        let today = calendar.startOfDay(for: now)
        guard let lastDay = calendar.date(byAdding: .day, value: horizonDays - 1, to: today) else { return [] }
        var schedule = MedicationSchedule(times: times, repeatRule: rule.scheduleRepeat(calendar: calendar, now: now), calendar: calendar)
        if case .once = rule {
            let todays = schedule.occurrences(title: title, detail: detail, isCritical: isCritical, from: today, through: today, now: now, calendar: calendar)
            if todays.isEmpty, let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) {
                schedule.repeatRule = .once(tomorrow)
                return schedule.occurrences(title: title, detail: detail, isCritical: isCritical, from: tomorrow, through: tomorrow, now: now, calendar: calendar)
            }
            return todays
        }
        return schedule.occurrences(title: title, detail: detail, isCritical: isCritical, from: today, through: lastDay, now: now, calendar: calendar)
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
