import Foundation

/// قاعدة تكرار الدواء بصيغة قابلة للحفظ مع بطاقة الدواء (نظير `RepeatRule` في شاشة الإضافة).
enum ScheduleRepeat: Codable, Equatable, Hashable {
    /// يوم واحد فقط (بداية اليوم).
    case once(Date)
    /// كل يوم.
    case daily
    /// أيام محددة من الأسبوع (الأحد = 1 … السبت = 7).
    case weekdays(Set<Int>)

    var title: String {
        switch self {
        case .once: return "مرة واحدة"
        case .daily: return "يومياً"
        case .weekdays(let days):

            let calendar = Calendar.current
            var localized = calendar
            localized.locale = Locale(identifier: "ar")
            let names = [7, 1, 2, 3, 4, 5, 6].filter { days.contains($0) }.map { localized.shortWeekdaySymbols[$0 - 1] }
            return names.isEmpty ? "أيام محددة" : names.joined(separator: "، ")
        }
    }

    /// هل تنطبق القاعدة على هذا اليوم؟
    func applies(to day: Date, calendar: Calendar = .current) -> Bool {
        switch self {
        case .once(let date): calendar.isDate(date, inSameDayAs: day)
        case .daily: true
        case .weekdays(let days): days.contains(calendar.component(.weekday, from: day))
        }
    }

    var isRecurring: Bool {
        if case .once = self { return false }
        return true
    }
}

/// جدول الدواء المحفوظ: أوقات اليوم (بالدقائق من منتصف الليل) وقاعدة التكرار.
///
/// يُحفظ مع `MedicationInfo` حتى يُمدَّد الجدول تلقائياً عند اقتراب نهاية الجرعات المولَّدة،
/// وحتى يمكن تعديل الأوقات لاحقاً من شاشة تفاصيل الدواء دون إعادة إدخال الدواء.
struct MedicationSchedule: Codable, Equatable {
    /// أوقات اليوم مرتبة تصاعدياً.
    var minutes: [Int]
    var repeatRule: ScheduleRepeat

    /// عدد الأيام التي تُولَّد الجرعات لها مسبقاً.
    static let horizonDays = 14
    /// الجرعة التي مضى على وقتها أكثر من هذا عند الإضافة لا تُجدول لليوم نفسه (تبدأ من الجرعة التالية).
    static let pastGrace: TimeInterval = 15 * 60

    init(minutes: [Int], repeatRule: ScheduleRepeat) {
        self.minutes = Array(Set(minutes.map { min(max($0, 0), 23 * 60 + 59) })).sorted()
        self.repeatRule = repeatRule
    }

    init(times: [Date], repeatRule: ScheduleRepeat, calendar: Calendar = .current) {
        self.init(minutes: times.map { DailyRoutine.minutes(of: $0, calendar: calendar) }, repeatRule: repeatRule)
    }

    /// أوقات اليوم كتواريخ على يوم معيّن.
    func times(on day: Date, calendar: Calendar = .current) -> [Date] {
        minutes.compactMap { calendar.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: day) }
    }

    /// أوقات اليوم ممثَّلة على اليوم الحالي، للعرض في القوائم.
    func displayTimes(calendar: Calendar = .current, now: Date = .now) -> [Date] {
        times(on: now, calendar: calendar)
    }

    var summary: String {
        let perDay = minutes.count
        switch repeatRule {
        case .once: return perDay > 1 ? "مرة واحدة، \(perDay) جرعات" : "مرة واحدة"
        case .daily: return perDay > 1 ? "يومياً، \(perDay) مرات" : "يومياً"
        case .weekdays: return repeatRule.title
        }
    }

    /// يولّد جرعات الفترة من `start` (شاملاً) إلى `end` (شاملاً)، متجاوزاً الأوقات التي مضت قبل `now` بأكثر من المهلة.
    func occurrences(
        title: String,
        detail: String,
        isCritical: Bool,
        from start: Date,
        through end: Date,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [ReminderItem] {
        var result: [ReminderItem] = []
        var day = calendar.startOfDay(for: start)
        let lastDay = calendar.startOfDay(for: end)
        let cutoff = now.addingTimeInterval(-Self.pastGrace)
        while day <= lastDay {
            if repeatRule.applies(to: day, calendar: calendar) {
                for time in times(on: day, calendar: calendar) where time >= cutoff {
                    result.append(ReminderItem(title: title, detail: detail, time: time, type: .medication, isCritical: isCritical))
                }
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result
    }

    /// يستنتج الجدول من الجرعات المحفوظة للأدوية المضافة قبل حفظ الجدول صراحةً.
    ///
    /// الأوقات: ما يتكرر في أكثر من يوم (حتى لا تُحسب جرعة أُجِّلت مرة كوقت أصلي)، أو كل الأوقات إن وُجد يوم واحد.
    /// التكرار: يوم واحد = مرة واحدة؛ أيام متتالية بلا فجوات = يومياً؛ وإلا أيام الأسبوع التي ظهرت فيها الجرعات.
    static func inferred(from doses: [ReminderItem], calendar: Calendar = .current) -> MedicationSchedule? {
        guard !doses.isEmpty else { return nil }
        let days = Set(doses.map { calendar.startOfDay(for: $0.time) }).sorted()
        var counts: [Int: Set<Date>] = [:]
        for dose in doses {
            counts[DailyRoutine.minutes(of: dose.time, calendar: calendar), default: []].insert(calendar.startOfDay(for: dose.time))
        }
        let minutes: [Int]
        if days.count == 1 {
            minutes = Array(counts.keys)
        } else {
            let repeated = counts.filter { $0.value.count >= 2 }.map(\.key)
            minutes = repeated.isEmpty ? Array(counts.keys) : repeated
        }
        guard !minutes.isEmpty, let first = days.first, let last = days.last else { return nil }

        let rule: ScheduleRepeat
        if days.count == 1 {
            rule = .once(first)
        } else {
            let span = (calendar.dateComponents([.day], from: first, to: last).day ?? 0) + 1
            if days.count == span {
                rule = .daily
            } else {
                let weekdays = Set(days.map { calendar.component(.weekday, from: $0) })
                rule = weekdays.count == 7 ? .daily : .weekdays(weekdays)
            }
        }
        return MedicationSchedule(minutes: minutes, repeatRule: rule)
    }
}

/// خيارات تأجيل الجرعة المعروضة في البطاقات والإشعارات.
enum SnoozeOption: Int, CaseIterable, Identifiable {
    case tenMinutes = 10
    case fifteenMinutes = 15
    case thirtyMinutes = 30
    case oneHour = 60
    case twoHours = 120

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .tenMinutes: "١٠ دقائق"
        case .fifteenMinutes: "ربع ساعة"
        case .thirtyMinutes: "نصف ساعة"
        case .oneHour: "ساعة"
        case .twoHours: "ساعتان"
        }
    }

    var minutes: Int { rawValue }
}
