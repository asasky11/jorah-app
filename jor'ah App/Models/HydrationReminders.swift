import Foundation
import Observation
import UserNotifications

/// ما يلزم لجدولة تذكيرات الماء: التفعيل، الفاصل، روتين اليوم، والنغمة.
struct HydrationPlan: Equatable {
    var isEnabled: Bool
    var intervalHours: Int
    var routine: DailyRoutine
    var tone: NotificationTone
}

/// تذكيرات شرب الماء مع رسائل توعية صحية، موزّعة بين الاستيقاظ والنوم بفاصل يختاره المستخدم.
///
/// تُجدول كإشعارات يومية متكررة بمعرّفات تبدأ بـ `water.`، وعددها لا يتجاوز ٧ حتى تبقى ضمن
/// حد النظام (٦٤ إشعاراً) مع إشعارات الجرعات.
enum HydrationReminderScheduler {
    static let identifierPrefix = "water."
    static let maxReminders = 7
    static let intervalOptions = [2, 3, 4]

    /// رسائل التوعية؛ تُوزَّع على أوقات اليوم وتتبدّل مع الأيام في بطاقة الإعدادات.
    static let tips: [String] = [
        "كوب ماء الآن يساعد كليتيك على التخلص من بقايا الأدوية.",
        "الجفاف يزيد الدوخة وخطر السقوط لدى كبار السن. اشرب كوباً.",
        "اشرب الماء مع الدواء بكوب كامل، لا برشفة واحدة، ليصل الدواء بسلام.",
        "العطش يأتي متأخراً بعد الستين. لا تنتظره، اشرب الآن.",
        "لون البول الداكن علامة على نقص الماء. كوب الآن يعيده فاتحاً.",
        "الماء يساعد على التركيز والذاكرة. كوب صغير يكفي.",
        "في الطقس الحار يحتاج جسمك ماءً أكثر، خاصة مع مدرّات البول.",
        "رشفات متفرقة على مدار اليوم أفضل من كمية كبيرة دفعة واحدة.",
        "اشرب كوباً قبل الوجبة بنصف ساعة؛ يساعد الهضم وامتصاص الدواء.",
        "الشاي والقهوة لا يعوّضان الماء. اجعل كوب الماء هو الأساس.",
        "الإمساك من أول علامات قلة الماء. كوب الآن يساعد.",
        "احتفظ بزجاجة ماء قريبة منك دائماً لتتذكر الشرب.",
        "الصداع الخفيف قد يكون عطشاً. جرّب كوب ماء قبل المسكّن.",
        "الماء يخفف جفاف الفم الذي تسببه بعض الأدوية.",
        "هدفك اليوم ٨ أكواب تقريباً، إلا إن حدّد طبيبك كمية أخرى."
    ]

    /// أوقات التذكير اليومية بالدقائق من منتصف الليل: من بعد الاستيقاظ بساعة إلى قبل النوم بساعة.
    static func reminderMinutes(for plan: HydrationPlan) -> [Int] {
        let interval = max(1, plan.intervalHours) * 60
        let start = plan.routine.wakeMinutes + 60
        let end = plan.routine.bedtimeMinutes - 60
        guard end > start else { return [] }
        return Array(stride(from: start, through: end, by: interval).prefix(maxReminders))
    }

    /// نصيحة اليوم للعرض داخل التطبيق، تتبدّل يومياً.
    static func tipOfTheDay(_ date: Date = .now) -> String {
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 0
        return tips[dayOfYear % tips.count]
    }

    /// يعيد بناء تذكيرات الماء وفق الخطة؛ يحذفها كلها عند الإيقاف.
    static func sync(_ plan: HydrationPlan) {
        let center = UNUserNotificationCenter.current()
        Task {
            let stale = await center.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: stale)
            guard plan.isEnabled else { return }
            guard await NotificationService.shared.requestAuthorizationIfNeeded() else { return }

            for (index, minutes) in reminderMinutes(for: plan).enumerated() {
                let content = UNMutableNotificationContent()
                content.title = "وقت شرب الماء 💧"
                content.body = tips[index % tips.count]
                content.sound = NotificationService.sound(for: plan.tone)
                content.threadIdentifier = "hydration"
                content.attachAppLogo()
                var components = DateComponents()
                components.hour = minutes / 60
                components.minute = minutes % 60
                let request = UNNotificationRequest(
                    identifier: "\(identifierPrefix)\(index)",
                    content: content,
                    trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                )
                try? await center.add(request)
            }
        }
    }
}

/// كمية ماء واحدة سُجّلت، بوقتها؛ وحدة سجل شرب الماء اليومي.
struct HydrationEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let amountML: Int
    let loggedAt: Date

    init(id: UUID = UUID(), amountML: Int, loggedAt: Date = .now) {
        self.id = id
        self.amountML = amountML
        self.loggedAt = loggedAt
    }
}

/// مجموع ما شُرب في يوم مضى، يُحفظ عند تبدّل اليوم لبناء إحصاءات الفترات السابقة.
struct HydrationDay: Codable, Identifiable, Equatable {
    /// بداية اليوم.
    let day: Date
    var totalML: Int

    var id: Date { day }
}

/// سجل شرب الماء اليومي: كل كمية سُجّلت بوقتها، يُصفَّر تلقائياً مع تبدّل اليوم، ليُبنى عليه إحصاء اليوم.
@Observable
final class HydrationLogModel {
    /// الهدف اليومي بالمليلتر (يقارب ثمانية أكواب من ٢٥٠ مل).
    static let dailyGoalML = 2000

    /// أحجام قوارير الماء الشائعة في السوق، من الأصغر حتى لترين — أكبر وزن يستطيع الشخص حمله باستمرار.
    static let presetAmounts: [(title: String, ml: Int)] = [
        ("كوب", 200),
        ("قارورة صغيرة", 330),
        ("قارورة متوسطة", 500),
        ("قارورة", 1000),
        ("قارورة كبيرة", 1500),
        ("قارورة كبيرة جداً", 2000)
    ]

    /// كل الكميات المسجَّلة اليوم، الأقدم أولاً.
    private(set) var entriesToday: [HydrationEntry] = []

    /// مجموع ما سُجّل اليوم بالمليلتر.
    var mlToday: Int { entriesToday.reduce(0) { $0 + $1.amountML } }
    /// آخر كمية سُجّلت، لعرض زر التراجع السريع؛ لا شيء إن لم يُسجَّل شيء اليوم.
    var lastLoggedAmount: Int? { entriesToday.last?.amountML }

    /// مجاميع الأيام السابقة (بلا اليوم الحالي)، الأقدم أولاً، بحد أقصى ١٢٠ يوماً.
    private(set) var history: [HydrationDay] = []

    private let defaults: UserDefaults
    private let calendar: Calendar
    private static let entriesKey = "jorah.hydration.entriesToday"
    private static let dayKey = "jorah.hydration.loggedDay"
    private static let historyKey = "jorah.hydration.history"
    private static let maxHistoryDays = 120

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
        if let data = defaults.data(forKey: Self.historyKey),
           let saved = try? JSONDecoder().decode([HydrationDay].self, from: data) {
            history = saved
        }
        refreshIfNeeded()
    }

    /// يسجّل كمية ماء بالمليلتر بوقتها الحالي (كوب، قارورة، أو كمية مخصّصة يدخلها المستخدم).
    func logAmount(_ ml: Int, at date: Date = .now) {
        AgentSupervisor.shared.log(.hydration, "تسجيل ماء", outcome: .accepted, value: Double(ml))

        guard ml > 0 else { return }
        refreshIfNeeded()
        entriesToday.append(HydrationEntry(amountML: ml, loggedAt: date))
        persist()
    }

    /// يتراجع عن آخر كمية سُجّلت (تصحيح ضغطة بالخطأ).
    func undoLast() {
        refreshIfNeeded()
        guard !entriesToday.isEmpty else { return }
        entriesToday.removeLast()
        persist()
    }

    /// يحذف كمية معيّنة من سجل اليوم (من شاشة الإحصائية).
    func removeEntry(_ id: HydrationEntry.ID) {
        refreshIfNeeded()
        entriesToday.removeAll { $0.id == id }
        persist()
    }

    /// يُصفّر السجل إن تبدّل اليوم منذ آخر تسجيل؛ يُستدعى عند الإنشاء وعند عودة التطبيق للمقدمة.
    func refreshIfNeeded(now: Date = .now) {
        let today = calendar.startOfDay(for: now)
        if let savedDay = defaults.object(forKey: Self.dayKey) as? Date, calendar.isDate(savedDay, inSameDayAs: today) {
            if let data = defaults.data(forKey: Self.entriesKey),
               let saved = try? JSONDecoder().decode([HydrationEntry].self, from: data) {
                entriesToday = saved
            }
        } else {
            archivePreviousDay()
            entriesToday = []
            defaults.set(today, forKey: Self.dayKey)
            persist()
        }
    }

    /// يحفظ مجموع اليوم المنقضي في السجل التاريخي قبل تصفير اليوم الجديد.
    private func archivePreviousDay() {
        guard let savedDay = defaults.object(forKey: Self.dayKey) as? Date,
              let data = defaults.data(forKey: Self.entriesKey),
              let saved = try? JSONDecoder().decode([HydrationEntry].self, from: data) else { return }
        let total = saved.reduce(0) { $0 + $1.amountML }
        guard total > 0 else { return }
        let day = calendar.startOfDay(for: savedDay)
        history.removeAll { calendar.isDate($0.day, inSameDayAs: day) }
        history.append(HydrationDay(day: day, totalML: total))
        history.sort { $0.day < $1.day }
        if history.count > Self.maxHistoryDays { history.removeFirst(history.count - Self.maxHistoryDays) }
        if let encoded = try? JSONEncoder().encode(history) { defaults.set(encoded, forKey: Self.historyKey) }
    }

    // MARK: - الإحصاءات

    /// آخر `count` أياماً من الأقدم إلى اليوم، ويكون الأخير اليوم الحالي بمجموعه الحي؛ الأيام بلا تسجيل بصفر.
    func recentDays(_ count: Int, now: Date = .now) -> [HydrationDay] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            if offset == 0 { return HydrationDay(day: day, totalML: mlToday) }
            let total = history.first { calendar.isDate($0.day, inSameDayAs: day) }?.totalML ?? 0
            return HydrationDay(day: day, totalML: total)
        }
    }

    /// ملخص فترة: المتوسط على الأيام المسجَّلة فقط، وعدد أيام بلوغ الهدف، وأفضل يوم.
    struct Summary: Equatable {
        let days: [HydrationDay]
        let loggedDays: Int
        let averageML: Int
        let daysMetGoal: Int
        let best: HydrationDay?
    }

    func summary(days count: Int, now: Date = .now) -> Summary {
        let days = recentDays(count, now: now)
        let logged = days.filter { $0.totalML > 0 }
        let average = logged.isEmpty ? 0 : logged.reduce(0) { $0 + $1.totalML } / logged.count
        return Summary(
            days: days,
            loggedDays: logged.count,
            averageML: average,
            daysMetGoal: days.filter { $0.totalML >= Self.dailyGoalML }.count,
            best: logged.max { $0.totalML < $1.totalML }
        )
    }

    /// كمية مقترحة ليومك القادم بناءً على متوسط أيامك السبعة الماضية المسجَّلة (بدون اليوم): تزيد ٢٥٠ مل تدريجياً
    /// فوق المتوسط بدل القفز للهدف الكامل، ولا تتجاوز الهدف. `nil` إن لم يوجد سجل سابق كافٍ (يومان على الأقل).
    func suggestedTargetML(now: Date = .now) -> Int? {
        let past = recentDays(8, now: now).dropLast().filter { $0.totalML > 0 }
        guard past.count >= 2 else { return nil }
        let average = past.reduce(0) { $0 + $1.totalML } / past.count
        if average >= Self.dailyGoalML - 100 { return Self.dailyGoalML }
        let stepped = ((average + 250) + 25) / 50 * 50
        return min(Self.dailyGoalML, max(1000, stepped))
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(entriesToday) else { return }
        defaults.set(data, forKey: Self.entriesKey)
    }
}
