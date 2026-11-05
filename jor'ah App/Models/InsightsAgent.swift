import Foundation
import Observation
import UserNotifications

/// درجة أهمية النمط المكتشف.
enum InsightSeverity: Equatable {
    case info, attention, urgent
}

/// تعديل يقترحه المساعد ويمكن اعتماده بضغطة.
enum InsightAction: Equatable {
    case shiftMedication(name: String, minutes: Int)
    case widenSafeZone(byMeters: Double)
    case enableCaregiverLateAlerts
    case refill(name: String)
}

/// نمط سلوكي مكتشف مع شرحه والتعديل المقترح.
struct BehaviorInsight: Identifiable, Equatable {
    /// مفتاح ثابت يسمح بإخفاء النمط مؤقتاً بعد الاطلاع عليه.
    let id: String
    let symbolName: String
    let severity: InsightSeverity
    let title: String
    let detail: String
    let suggestion: String
    let action: InsightAction?
    let actionTitle: String?
}

/// نصيحة بسيطة لمقدم الرعاية لتحسين يوم المريض.
struct CareTip: Identifiable, Equatable {
    let id: String
    let symbolName: String
    let category: String
    let title: String
    let text: String
}

/// نتيجة التحليل الكاملة لفترة معيّنة.
struct InsightsReport: Equatable {
    let periodDays: Int
    let dosesAnalyzed: Int
    let adherenceLast7: Double?
    let adherencePrevious7: Double?
    let exitsCount: Int
    let insights: [BehaviorInsight]
    let tips: [CareTip]
}

/// رسالة من المساعد تُحفظ داخل التطبيق (وتُرسل كإشعار نظامي أيضاً).
struct AgentMessage: Identifiable, Codable, Equatable {
    enum Kind: String, Codable {
        case insight, change, status
    }

    let id: UUID
    let date: Date
    let kind: Kind
    let title: String
    let body: String

    var symbolName: String {
        switch kind {
        case .insight: "exclamationmark.bubble.fill"
        case .change: "arrow.triangle.2.circlepath"
        case .status: "chart.bar.doc.horizontal.fill"
        }
    }
}

/// مساعد الرعاية الذكي: يحلّل البيانات على الجهاز فقط ويستخرج أنماطاً ونصائح، دون إرسال أي بيانات.
@Observable
final class InsightsAgent {
    /// الأنماط التي أخفاها المستخدم مع وقت الإخفاء؛ تعود للظهور بعد أسبوع إن استمرت.
    private(set) var dismissed: [String: Date]
    /// التعديلات التي اعتُمدت، لتأكيدها في الواجهة.
    private(set) var appliedActionIDs: Set<String> = []
    /// رسائل المساعد داخل التطبيق (الأحدث أولاً).
    private(set) var messages: [AgentMessage]
    /// الأنماط التي أُرسل عنها إشعار، لتجنب التكرار خلال ٢٤ ساعة.
    private(set) var notified: [String: Date]
    /// آخر مرة فتح فيها المستخدم قائمة الرسائل.
    private(set) var lastViewedMessagesAt: Date?

    private let defaults: UserDefaults
    private let dismissedKey = "jorah.insights.dismissed"
    private let messagesKey = "jorah.insights.messages"
    private let notifiedKey = "jorah.insights.notified"
    private let viewedKey = "jorah.insights.viewedAt"
    private let calendar = Calendar.current

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let decoder = JSONDecoder()
        dismissed = defaults.data(forKey: dismissedKey).flatMap { try? decoder.decode([String: Date].self, from: $0) } ?? [:]
        messages = defaults.data(forKey: messagesKey).flatMap { try? decoder.decode([AgentMessage].self, from: $0) } ?? []
        notified = defaults.data(forKey: notifiedKey).flatMap { try? decoder.decode([String: Date].self, from: $0) } ?? [:]
        lastViewedMessagesAt = defaults.object(forKey: viewedKey) as? Date
    }

    /// عدد رسائل المساعد التي لم يطّلع عليها المستخدم بعد.
    var unreadCount: Int {
        guard let lastViewedMessagesAt else { return messages.count }
        return messages.filter { $0.date > lastViewedMessagesAt }.count
    }

    func markMessagesViewed(now: Date = .now) {
        lastViewedMessagesAt = now
        defaults.set(now, forKey: viewedKey)
    }

    // MARK: - الإشعارات الاستباقية

    /// يحلّل البيانات ويرسل إشعاراً عن كل خلل جديد يراه، ويحدّث ملخص الحالة اليومي.
    func runProactiveCheck(
        home: HomeModel,
        monitor: SafeZoneMonitor,
        caregivers: CaregiverModel,
        profile: MedicalProfile?,
        isEnabled: Bool,
        now: Date = .now
    ) async {
        guard isEnabled else {
            NotificationService.shared.cancel(id: "assistant.dailyStatus")
            return
        }
        let report = analyze(home: home, monitor: monitor, caregivers: caregivers, profile: profile, now: now)
        guard await NotificationService.shared.requestAuthorizationIfNeeded() else { return }

        for insight in report.insights where insight.severity != .info && !wasNotifiedRecently(insight.id, now: now) {
            // العاجل يمرّ فوراً؛ غير العاجل يقرره منسق الإشعارات (الآن أو في الملخص) حسب حالة المستخدم.
            NotificationAgent.shared.route(id: "assistant.\(insight.id)", title: insight.title, body: insight.detail + " " + insight.suggestion, kind: .assistant, urgent: insight.severity == .urgent) {
                NotificationService.shared.post(
                    id: "assistant.\(insight.id)",
                    title: insight.title,
                    body: insight.detail + " " + insight.suggestion,
                    level: insight.severity == .urgent ? .timeSensitive : .active
                )
            }
            notified[insight.id] = now
            record(.insight, title: insight.title, body: insight.suggestion, at: now)
            AgentSupervisor.shared.log(.insights, "رصد نمط", outcome: .info, detail: insight.title)

        }

        // ملخص الحالة كل صباح في التاسعة، يُحدَّث نصه مع كل فحص.
        var status = "اليوم \(home.totalDoses) جرعات"
        if let last7 = report.adherenceLast7 {
            status += "، والتزام الأسبوع \(Int((last7 * 100).rounded()))٪"
        }
        status += report.insights.isEmpty ? ". لا ملاحظات لديّ، يوماً هانئاً." : ". لديّ \(report.insights.count) ملاحظات في مساعد الرعاية."
        NotificationService.shared.scheduleDaily(id: "assistant.dailyStatus", hour: 9, minute: 0, title: "ملخص الحالة من مساعد جرعة", body: status)
        persist()
    }

    private func wasNotifiedRecently(_ id: String, now: Date) -> Bool {
        guard let date = notified[id] else { return false }
        return now.timeIntervalSince(date) < 24 * 60 * 60
    }

    private func record(_ kind: AgentMessage.Kind, title: String, body: String, at date: Date = .now) {
        messages.insert(AgentMessage(id: UUID(), date: date, kind: kind, title: title, body: body), at: 0)
        if messages.count > 30 { messages.removeLast(messages.count - 30) }
    }

    // MARK: - التحليل

    func analyze(
        home: HomeModel,
        monitor: SafeZoneMonitor,
        caregivers: CaregiverModel,
        profile: MedicalProfile?,
        now: Date = .now,
        periodDays: Int = 14
    ) -> InsightsReport {
        let windowStart = calendar.date(byAdding: .day, value: -periodDays, to: now) ?? now
        let doses = home.items.filter { $0.type == .medication && $0.time >= windowStart && $0.time <= now }
        var insights: [BehaviorInsight] = []

        insights += delayInsights(doses: doses, now: now)
        insights += missedByPeriodInsights(doses: doses, caregivers: caregivers)
        insights += snoozeInsights(doses: doses)
        insights += stockInsights(home: home)
        insights += safeZoneInsights(monitor: monitor, now: now)

        let last7 = adherence(doses: doses, from: calendar.date(byAdding: .day, value: -7, to: now) ?? now, to: now)
        let previous7 = adherence(
            doses: doses,
            from: windowStart,
            to: calendar.date(byAdding: .day, value: -7, to: now) ?? now
        )
        if let last7, let previous7 {
            if last7 - previous7 >= 0.15 {
                insights.append(BehaviorInsight(
                    id: "trend.up", symbolName: "chart.line.uptrend.xyaxis", severity: .info,
                    title: "الالتزام يتحسن",
                    detail: "نسبة الالتزام هذا الأسبوع \(percent(last7)) مقابل \(percent(previous7)) الأسبوع الماضي.",
                    suggestion: "استمر على الروتين نفسه، وأخبر المريض بإنجازه؛ التشجيع يرسّخ العادة.",
                    action: nil, actionTitle: nil
                ))
            } else if previous7 - last7 >= 0.15 {
                insights.append(BehaviorInsight(
                    id: "trend.down", symbolName: "chart.line.downtrend.xyaxis", severity: .attention,
                    title: "الالتزام يتراجع",
                    detail: "انخفضت نسبة الالتزام من \(percent(previous7)) إلى \(percent(last7)) خلال أسبوع.",
                    suggestion: "راجع ما تغيّر في الروتين (نوم، زيارات، تغيّر مكان الدواء) وأعد الأدوية إلى مكان ثابت ومرئي.",
                    action: nil, actionTitle: nil
                ))
            }
        }

        let visible = insights.filter { !isDismissed($0.id, now: now) }
            .sorted { rank($0.severity) > rank($1.severity) }

        return InsightsReport(
            periodDays: periodDays,
            dosesAnalyzed: doses.count,
            adherenceLast7: last7,
            adherencePrevious7: previous7,
            exitsCount: monitor.events.filter { $0.kind.isOutside && $0.date >= windowStart }.count,
            insights: visible,
            tips: dailyTips(insights: insights, profile: profile, now: now)
        )
    }

    // MARK: - الأنماط

    /// تأخر متكرر في تناول دواء معيّن عن موعده.
    private func delayInsights(doses: [ReminderItem], now: Date) -> [BehaviorInsight] {
        let grouped = Dictionary(grouping: doses.filter { $0.delayMinutes != nil }, by: \.title)
        return grouped.compactMap { name, items -> BehaviorInsight? in
            guard items.count >= 3 else { return nil }
            let delays = items.compactMap(\.delayMinutes).sorted()
            let median = delays[delays.count / 2]
            guard median >= 20 else { return nil }
            let shift = Int((median / 15).rounded()) * 15
            return BehaviorInsight(
                id: "delay.\(name)",
                symbolName: "clock.badge.exclamationmark",
                severity: median >= 45 ? .attention : .info,
                title: "\(name) يُؤخذ متأخراً عادةً",
                detail: "في \(items.count) جرعات كان التأخر الوسيط نحو \(Int(median)) دقيقة عن الموعد المحدد.",
                suggestion: "الأرجح أن الموعد الحالي لا يوافق روتين المريض. نقل الجرعة \(shift) دقيقة يجعلها في وقتها الطبيعي ويقلل التنبيهات المزعجة.",
                action: .shiftMedication(name: name, minutes: shift),
                actionTitle: "نقل الجرعات القادمة \(shift) دقيقة"
            )
        }
    }

    /// جرعات تُفوَّت في فترة معيّنة من اليوم (مثل المساء).
    private func missedByPeriodInsights(doses: [ReminderItem], caregivers: CaregiverModel) -> [BehaviorInsight] {
        let settled = doses.filter { $0.status != .pending || $0.time < .now.addingTimeInterval(-60 * 60) }
        let byPeriod = Dictionary(grouping: settled, by: \.period)
        return byPeriod.compactMap { period, items -> BehaviorInsight? in
            let missed = items.filter { $0.status == .skipped || ($0.status == .pending) }.count
            guard items.count >= 4, Double(missed) / Double(items.count) >= 0.4 else { return nil }
            let lateAlertsEnabled = caregivers.caregivers.contains { $0.status == .active && $0.notifications.doseLate }
            let eveningHint = (period == .evening || period == .night)
                ? " فترة المساء صعبة على كثير من مرضى الزهايمر (ما يُعرف بتوتر الغروب)، فاربط الجرعة بوجبة العشاء أو بروتين ثابت كالشاي، وخفّف الضوضاء والأضواء القوية قبلها."
                : " اربط الجرعة بعادة ثابتة في هذه الفترة (الإفطار أو الصلاة) ليتذكرها المريض دون جهد."
            return BehaviorInsight(
                id: "missed.\(period)",
                symbolName: period.symbolName,
                severity: .attention,
                title: "جرعات \(period.title) تُفوَّت كثيراً",
                detail: "فاتت \(missed) من \(items.count) جرعات في \(period.title) خلال الفترة المحلّلة.",
                suggestion: "اجعل التنبيه يصل إلى مقدم الرعاية عند تأخر الجرعة ليتصل أو يذكّر بلطف." + eveningHint,
                action: lateAlertsEnabled ? nil : .enableCaregiverLateAlerts,
                actionTitle: lateAlertsEnabled ? nil : "تفعيل تنبيه التأخر لمقدمي الرعاية"
            )
        }
    }

    /// تأجيل متكرر يدل على صعوبة في التفاعل مع التنبيه.
    private func snoozeInsights(doses: [ReminderItem]) -> [BehaviorInsight] {
        let totalSnoozes = doses.reduce(0) { $0 + $1.snoozeCount }
        guard doses.count >= 5, totalSnoozes >= 3 else { return [] }
        return [BehaviorInsight(
            id: "snooze.frequent",
            symbolName: "clock.arrow.circlepath",
            severity: .info,
            title: "التأجيل متكرر",
            detail: "أُجّلت الجرعات \(totalSnoozes) مرات في \(doses.count) جرعة.",
            suggestion: "التأجيل المتكرر يعني غالباً أن التنبيه يأتي في وقت مشغول أو أن الأزرار صغيرة. جرّب تقديم الموعد أو تفعيل وضع الرعاية الميسّر بأزراره الكبيرة.",
            action: nil, actionTitle: nil
        )]
    }

    /// مخزون قارب على النفاد.
    private func stockInsights(home: HomeModel) -> [BehaviorInsight] {
        home.medications.filter(\.isLowStock).map { info in
            BehaviorInsight(
                id: "stock.\(info.name)",
                symbolName: "shippingbox.fill",
                severity: info.isOutOfStock ? .urgent : .attention,
                title: info.isOutOfStock ? "نفدت علبة \(info.name)" : "علبة \(info.name) تقارب النفاد",
                detail: "المتبقي \(info.remainingCount) من \(info.packageSize) حبة.",
                suggestion: "اطلب العلبة قبل النفاد بيومين على الأقل؛ انقطاع الدواء يربك روتين المريض أكثر من أي شيء.",
                action: .refill(name: info.name),
                actionTitle: "تأكيد إعادة التعبئة"
            )
        }
    }

    /// أنماط الخروج من النطاق الآمن.
    private func safeZoneInsights(monitor: SafeZoneMonitor, now: Date) -> [BehaviorInsight] {
        let windowStart = calendar.date(byAdding: .day, value: -14, to: now) ?? now
        let events = monitor.events.filter { $0.date >= windowStart }.sorted { $0.date < $1.date }
        let exits = events.filter { $0.kind.isOutside }
        guard !exits.isEmpty else { return [] }

        // خروج قصير يعقبه عودة خلال ٢٠ دقيقة يُعدّ نزهة قصيرة لا ضياعاً.
        var shortTrips = 0
        for exit in exits {
            if let back = events.first(where: { $0.kind == .returned && $0.date > exit.date }),
               back.date.timeIntervalSince(exit.date) <= 20 * 60 {
                shortTrips += 1
            }
        }

        let periods = Dictionary(grouping: exits) { DayPeriod(date: $0.date) }
        let topPeriod = periods.max { $0.value.count < $1.value.count }?.key

        var insights: [BehaviorInsight] = []
        if exits.count >= 2, shortTrips == exits.count, let zone = monitor.zone {
            insights.append(BehaviorInsight(
                id: "zone.shortTrips",
                symbolName: "figure.walk",
                severity: .info,
                title: "خروج قصير ومتكرر",
                detail: "\(exits.count) خروجات عاد بعدها خلال دقائق؛ يبدو أنها نزهات قصيرة حول المنزل.",
                suggestion: "توسيع النطاق ١٠٠ متر يمنع التنبيهات غير الضرورية مع بقاء الحماية. والنزهة اليومية نفسها مفيدة: اقترح وقتاً ثابتاً لها بصحبة أحد.",
                action: .widenSafeZone(byMeters: 100),
                actionTitle: "توسيع النطاق إلى \(Int(zone.radius + 100)) م"
            ))
        } else {
            let periodText = topPeriod.map { " غالباً في \($0.title)" } ?? ""
            insights.append(BehaviorInsight(
                id: "zone.exits",
                symbolName: "location.slash.fill",
                severity: exits.count >= 3 ? .urgent : .attention,
                title: "خرج من النطاق الآمن \(exits.count) مرات",
                detail: "رُصد خروج من النطاق\(periodText) خلال آخر أسبوعين.",
                suggestion: "التجوال يزداد مع القلق أو الملل. جرّب نشاطاً هادئاً في ذلك الوقت، وثبّت صورة واسم مقدم الرعاية ورقمه في جيب المريض، وتأكد أن زر «طريقي إلى البيت» يعمل بعنوان صحيح.",
                action: nil, actionTitle: nil
            ))
        }
        return insights
    }

    // MARK: - النصائح

    /// ثلاث نصائح يومية: واحدة سياقية حسب الأنماط، والبقية تتبدل مع اليوم.
    private func dailyTips(insights: [BehaviorInsight], profile: MedicalProfile?, now: Date) -> [CareTip] {
        var selected: [CareTip] = []
        let ids = Set(insights.map(\.id))

        if ids.contains(where: { $0.hasPrefix("missed.evening") || $0.hasPrefix("missed.night") }), let tip = CareTip.library.first(where: { $0.id == "sundowning" }) {
            selected.append(tip)
        }
        if ids.contains(where: { $0.hasPrefix("zone.") }), let tip = CareTip.library.first(where: { $0.id == "wandering" }) {
            selected.append(tip)
        }
        if ids.contains(where: { $0.hasPrefix("delay.") }), let tip = CareTip.library.first(where: { $0.id == "anchor" }) {
            selected.append(tip)
        }

        let dayIndex = calendar.ordinality(of: .day, in: .year, for: now) ?? 0
        let rotation = CareTip.library.filter { tip in !selected.contains(where: { $0.id == tip.id }) }
        var offset = 0
        while selected.count < 3, offset < rotation.count {
            selected.append(rotation[(dayIndex + offset) % rotation.count])
            offset += 1
        }
        return selected
    }

    // MARK: - الإجراءات

    func dismiss(_ insight: BehaviorInsight, now: Date = .now) {
        dismissed[insight.id] = now
        AgentSupervisor.shared.log(.insights, "تجاهل توصية", outcome: .overridden, detail: insight.title)
        persist()
    }


    /// يطبّق التعديل المقترح على النماذج المعنية ويعلّم النمط كمعالَج.
    func apply(_ insight: BehaviorInsight, home: HomeModel, monitor: SafeZoneMonitor, caregivers: CaregiverModel) {
        guard let action = insight.action else { return }
        AgentSupervisor.shared.log(.insights, "تطبيق توصية", outcome: .accepted, detail: insight.title)

        switch action {
        case .shiftMedication(let name, let minutes):
            home.shiftUpcomingDoses(of: name, byMinutes: minutes)
        case .widenSafeZone(let meters):
            if var zone = monitor.zone {
                zone.radius += meters
                zone.redRadius = max(zone.redRadius, zone.radius + 100)
                monitor.saveZone(zone)
            }
        case .enableCaregiverLateAlerts:
            for var caregiver in caregivers.caregivers {
                caregiver.notifications.doseLate = true
                caregivers.update(caregiver)
            }
        case .refill(let name):
            home.refillMedication(named: name)
        }
        appliedActionIDs.insert(insight.id)
        // يُبلَّغ المستخدم بكل تغيير يجريه المساعد على جدوله.
        let changeTitle = insight.actionTitle ?? "تم تطبيق تعديل"
        NotificationService.shared.post(id: "assistant.change.\(insight.id)", title: "تم تعديل الجدول", body: changeTitle + " بناءً على: " + insight.title)
        record(.change, title: "تم تعديل الجدول", body: changeTitle)
        dismiss(insight)
    }

    // MARK: - مساعدات

    private func isDismissed(_ id: String, now: Date) -> Bool {
        guard let date = dismissed[id] else { return false }
        return now.timeIntervalSince(date) < 7 * 24 * 60 * 60
    }

    private func adherence(doses: [ReminderItem], from start: Date, to end: Date) -> Double? {
        let window = doses.filter { $0.time >= start && $0.time < end && $0.status != .pending }
        guard !window.isEmpty else { return nil }
        return Double(window.filter { $0.status == .taken }.count) / Double(window.count)
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))٪" }

    private func rank(_ severity: InsightSeverity) -> Int {
        switch severity {
        case .urgent: 3
        case .attention: 2
        case .info: 1
        }
    }

    private func persist() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(dismissed) { defaults.set(data, forKey: dismissedKey) }
        if let data = try? encoder.encode(messages) { defaults.set(data, forKey: messagesKey) }
        if let data = try? encoder.encode(notified) { defaults.set(data, forKey: notifiedKey) }
    }
}

extension CareTip {
    /// مكتبة نصائح بسيطة ومجرّبة في رعاية مرضى الزهايمر.
    static let library: [CareTip] = [
        CareTip(id: "routine", symbolName: "calendar.badge.clock", category: "الروتين",
                title: "روتين ثابت كل يوم",
                text: "الاستيقاظ والوجبات والأدوية والنوم في الأوقات نفسها تقلل الارتباك والقلق. التغييرات المفاجئة تربك المريض أكثر مما نتوقع."),
        CareTip(id: "anchor", symbolName: "link", category: "الأدوية",
                title: "اربط الدواء بعادة",
                text: "ضع الدواء بجانب كوب الشاي الصباحي أو على طاولة العشاء. العادة المرئية أقوى من أي تنبيه."),
        CareTip(id: "sundowning", symbolName: "sunset.fill", category: "المساء",
                title: "مساء هادئ يقلل توتر الغروب",
                text: "بعد العصر: أضواء دافئة، ضوضاء أقل، ولا نقاشات مرهقة. قيلولة قصيرة بعد الظهر لا تتجاوز ٣٠ دقيقة تساعد على مساء أهدأ."),
        CareTip(id: "light", symbolName: "sun.max.fill", category: "النوم",
                title: "ضوء الصباح ينظّم النوم",
                text: "١٥ دقيقة في ضوء النهار صباحاً تضبط ساعة الجسم وتحسّن النوم ليلاً وتقلل التجوال الليلي."),
        CareTip(id: "water", symbolName: "drop.fill", category: "التغذية",
                title: "كوب ماء مع كل جرعة",
                text: "الجفاف يزيد التشوش ويُضعف الذاكرة. اجعل الماء جزءاً من روتين الدواء، وقدّم الفواكه الغنية بالماء."),
        CareTip(id: "choices", symbolName: "hand.point.up.left.fill", category: "التواصل",
                title: "خياران فقط",
                text: "بدل «ماذا تريد أن تلبس؟» قل «الأزرق أم الأبيض؟». الخيارات القليلة تمنح المريض شعوراً بالاستقلال دون إرباك."),
        CareTip(id: "memory", symbolName: "photo.on.rectangle", category: "الذاكرة",
                title: "دقائق مع الصور القديمة",
                text: "تصفّح صور العائلة والأماكن القديمة معاً يومياً. الذكريات البعيدة تبقى أطول، واستحضارها يبعث الطمأنينة."),
        CareTip(id: "music", symbolName: "music.note", category: "النشاط",
                title: "موسيقى أو أناشيد مألوفة",
                text: "الألحان التي يحبها المريض من شبابه تهدّئه وتحسّن مزاجه، خاصة وقت الاستحمام أو قبل النوم."),
        CareTip(id: "wandering", symbolName: "figure.walk.motion", category: "الأمان",
                title: "نزهة يومية في وقت ثابت",
                text: "المشي اليومي بصحبة أحد يقلل التجوال غير المقصود. ضع في جيب المريض بطاقة باسمه ورقم مقدم الرعاية."),
        CareTip(id: "labels", symbolName: "tag.fill", category: "البيئة",
                title: "لافتات بسيطة في البيت",
                text: "صور أو كلمات كبيرة على أبواب الحمام والمطبخ وأدراج الملابس تقلل الإحباط وتحافظ على الاستقلالية."),
        CareTip(id: "patience", symbolName: "heart.fill", category: "التواصل",
                title: "لا تصحّح، طمئن",
                text: "إذا أخطأ المريض في اسم أو تاريخ فلا تجادله؛ انتقل بلطف إلى موضوع آخر. الجدال يزيد القلق ولا يصحح الذاكرة."),
        CareTip(id: "selfcare", symbolName: "person.fill.checkmark", category: "مقدم الرعاية",
                title: "اعتنِ بنفسك أيضاً",
                text: "راحتك جزء من رعاية المريض. اطلب من شريك رعاية أن يتناوب معك ساعات أسبوعياً، واستخدم مشاركة الجدول في جرعة.")
    ]
}
