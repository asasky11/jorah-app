import Foundation
import UserNotifications

/// إجراء قادم من إشعار تذكير: زر في شاشة القفل أو نقرة على الإشعار نفسه.
enum ReminderNotificationAction: Equatable {
    case taken(ReminderItem.ID)
    case snooze(ReminderItem.ID)
    case snoozeHour(ReminderItem.ID)
    case skip(ReminderItem.ID)

    case directions(ReminderItem.ID)
    case open(ReminderItem.ID)
}

/// خيار المستخدم من إشعار «أعد صرف الدواء»: إعادة الصرف (تعبئة كاملة) أو إعلان انتهاء العلاج.
enum RefillNotificationAction: Equatable {
    case refill(medicationName: String)
    case courseFinished(medicationName: String)
}

/// يجدول الإشعارات المحلية لجرعات الدواء والمواعيد الطبية من بيانات `HomeModel`.
///
/// في كل مزامنة تُحذف إشعارات التذكير السابقة ويُعاد بناؤها من العناصر المعلّقة خلال الأيام القادمة،
/// حتى تبقى الإشعارات مطابقة للجدول بعد كل تناول أو تأجيل أو تعديل.
/// في وضع الزهايمر تُضاف تذكيرات متابعة كل عشر دقائق حتى يؤكد المريض تناول الجرعة،
/// وإشعار صباحي في يوم أي موعد طبي.
@Observable
final class ReminderScheduler {
    static let medicationCategory = "MED_CATEGORY"
    static let appointmentCategory = "APPT_CATEGORY"
    static let takenAction = "TAKEN_ACTION"
    static let snoozeAction = "SNOOZE_ACTION"
    static let snoozeHourAction = "SNOOZE_HOUR_ACTION"

    static let skipAction = "SKIP_ACTION"
    static let directionsAction = "DIRECTIONS_ACTION"
    static let checkInCategory = "CHECKIN_CATEGORY"
    static let checkInComfortableAction = "CHECKIN_COMFORTABLE_ACTION"
    static let checkInDizzyAction = "CHECKIN_DIZZY_ACTION"
    static let checkInStomachAction = "CHECKIN_STOMACH_ACTION"
    static let checkInTiredAction = "CHECKIN_TIRED_ACTION"
    static let refillCategory = "REFILL_CATEGORY"
    static let refillNowAction = "REFILL_NOW_ACTION"
    static let courseFinishedAction = "COURSE_FINISHED_ACTION"

    /// بادئة كل معرّفات إشعارات التذكير، لتمييزها عن إشعارات المساعد والنطاق الآمن.
    private static let identifierPrefix = "reminder."
    /// بادئة إشعار متابعة ما بعد الجرعة؛ مختلفة عمداً عن `identifierPrefix` حتى لا تحذفها `sync()` كإشعارات تذكير قديمة.
    private static let checkInIdentifierPrefix = "checkin."
    /// المهلة قبل سؤال «كيف تشعر الآن؟» بعد أي جرعة.
    static let checkInDelay: TimeInterval = 2 * 60 * 60
    /// الحد الأقصى للإشعارات المجدولة (النظام يسمح بـ 64 لكل التطبيق).
    private static let maxRequests = 56
    private static let horizonDays = 7
    /// فواصل تذكيرات المتابعة بعد وقت الجرعة في وضع الزهايمر، بالدقائق.
    private static let followUpMinutes = [10, 20, 30]
    /// ساعة الإشعار الصباحي بيوم الموعد في وضع الزهايمر.
    private static let morningBriefingHour = 8

    /// ما يحتاجه المجدول من حالة التطبيق لبناء الإشعارات.
    struct Plan: Equatable {
        var items: [ReminderItem]
        var medications: [MedicationInfo]
        var medicationsEnabled: Bool
        var appointmentsEnabled: Bool
        var timeSensitive: Bool
        var isAlzheimerMode: Bool
        var caregiverName: String
        /// نغمة الإشعار من الإعدادات؛ تغييرها يعيد بناء الإشعارات لأن الصوت يُحفظ داخل كل طلب.
        var tone: NotificationTone = .gentleBell
        /// عدد أيام الالتزام المتتالية، لاختيار رسالة تحفيزية بدل نص «حان وقت الدواء» الثابت.
        var streakDays: Int = 0
        /// المنبه العاطفي لكل دواء (صوت القريب وصورته) في وضع الزهايمر؛ يحل محل الرنة التقليدية.
        var familiarAssets: [String: FamiliarVoiceAsset] = [:]
    }


    /// آخر عدد إشعارات مجدولة، للعرض التشخيصي.
    private(set) var scheduledCount = 0

    private let center = UNUserNotificationCenter.current()
    private var syncTask: Task<Void, Never>?
    private let arabic = Locale(identifier: "ar")
    private let calendar = Calendar.current

    // MARK: - التسجيل

    /// يسجّل فئات الإشعارات وأزرارها؛ يُستدعى مرة عند الإقلاع قبل وصول أي استجابة.
    static func registerCategories() {
        let taken = UNNotificationAction(
            identifier: takenAction,
            title: "أخذت الدواء",
            options: [],
            icon: .init(systemImageName: "checkmark.circle.fill")
        )
        let snooze = UNNotificationAction(
            identifier: snoozeAction,
            title: "تأجيل ١٥ دقيقة",
            options: [],
            icon: .init(systemImageName: "clock.arrow.circlepath")
        )
        let snoozeHour = UNNotificationAction(
            identifier: snoozeHourAction,
            title: "تأجيل ساعة",
            options: [],
            icon: .init(systemImageName: "clock.badge")
        )
        let skip = UNNotificationAction(
            identifier: skipAction,
            title: "تخطّي هذه الجرعة",
            options: [.destructive],
            icon: .init(systemImageName: "xmark.circle")
        )

        let directions = UNNotificationAction(
            identifier: directionsAction,
            title: "طريقي إلى العيادة",
            options: [.foreground],
            icon: .init(systemImageName: "map.fill")
        )
        let medication = UNNotificationCategory(
            identifier: medicationCategory,
            actions: [taken, snooze, snoozeHour, skip],

            intentIdentifiers: [],
            hiddenPreviewsBodyPlaceholder: "تذكير بالدواء",
            options: []
        )
        let appointment = UNNotificationCategory(
            identifier: appointmentCategory,
            actions: [directions],
            intentIdentifiers: [],
            hiddenPreviewsBodyPlaceholder: "تذكير بموعد طبي",
            options: []
        )
        // متابعة ما بعد الجرعة: أربعة أفعال بلمسة واحدة بلا كتابة، تعمل في الخلفية دون فتح التطبيق.
        let comfortable = UNNotificationAction(identifier: checkInComfortableAction, title: "😊 مرتاح", options: [])
        let dizzy = UNNotificationAction(identifier: checkInDizzyAction, title: "😵‍💫 دوخة", options: [])
        let stomach = UNNotificationAction(identifier: checkInStomachAction, title: "🤢 انزعاج بالمعدة", options: [])
        let tired = UNNotificationAction(identifier: checkInTiredAction, title: "🥱 تعب عام", options: [])
        let checkIn = UNNotificationCategory(
            identifier: checkInCategory,
            actions: [comfortable, dizzy, stomach, tired],
            intentIdentifiers: [],
            hiddenPreviewsBodyPlaceholder: "كيف تشعر بعد الجرعة؟",
            options: []
        )
        // إشعار إعادة الصرف: خياران بلمسة واحدة، إعادة الصرف أو «انتهى العلاج» (لا جرعات قادمة ولا تذكير).
        let refillNow = UNNotificationAction(
            identifier: refillNowAction,
            title: "إعادة الصرف",
            options: [],
            icon: .init(systemImageName: "arrow.clockwise")
        )
        let courseFinished = UNNotificationAction(
            identifier: courseFinishedAction,
            title: "انتهى العلاج",
            options: [],
            icon: .init(systemImageName: "checkmark.seal")
        )
        let refill = UNNotificationCategory(
            identifier: refillCategory,
            actions: [refillNow, courseFinished],
            intentIdentifiers: [],
            hiddenPreviewsBodyPlaceholder: "تذكير بإعادة صرف الدواء",
            options: []
        )
        // استدعاء واحد يضم كل الفئات معاً؛ كل استدعاء لاحق يستبدل القائمة كلها لا يضيف إليها.
        UNUserNotificationCenter.current().setNotificationCategories([medication, appointment, checkIn, refill])
    }

    // MARK: - المزامنة

    /// يعيد بناء الإشعارات بعد ثانية من آخر تغيير، حتى لا تتكرر العملية مع كل ضغطة.
    func scheduleSync(_ plan: Plan) {
        syncTask?.cancel()
        syncTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await sync(plan)
        }
    }

    /// يحذف إشعارات التذكير الحالية ويجدول الجديدة فوراً.
    func sync(_ plan: Plan, now: Date = .now) async {
        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        guard await NotificationService.shared.requestAuthorizationIfNeeded() else {
            scheduledCount = 0
            return
        }

        let requests = buildRequests(plan, now: now)
        for request in requests {
            try? await center.add(request)
        }
        scheduledCount = requests.count
    }

    /// يبني كل الإشعارات المطلوبة ثم يحتفظ بأقربها زمنياً ضمن الحد الأقصى.
    private func buildRequests(_ plan: Plan, now: Date) -> [UNNotificationRequest] {
        let horizon = calendar.date(byAdding: .day, value: Self.horizonDays, to: now) ?? now
        var scheduled: [(date: Date, request: UNNotificationRequest)] = []

        for item in plan.items where item.status == .pending && item.time <= horizon {
            switch item.type {
            case .medication where plan.medicationsEnabled:
                scheduled.append(contentsOf: medicationRequests(for: item, plan: plan, now: now))
            case .appointment where plan.appointmentsEnabled:
                scheduled.append(contentsOf: appointmentRequests(for: item, plan: plan, now: now))
            default:
                continue
            }
        }

        // تذكير بقرب انتهاء الأدوية محددة المدة (كورس قصير)، بمعزل عن جرعات اليوم.
        if plan.medicationsEnabled {
            // الدواء الذي أعلن المستخدم انتهاء علاجه لا يُذكَّر بقرب نهايته ولا بإعادة صرفه.
            for medication in plan.medications where medication.courseEndDate != nil && !medication.isCourseFinished {
                scheduled.append(contentsOf: courseEndingRequests(for: medication, now: now))
            }
            // خوارزمية المخزون: تنبيه إعادة الصرف قبل النفاد بـ ٤٨ ساعة، إتلاف القطرة بعد ٢٨ يوماً، وتهنئة إتمام الكورس.
            for medication in plan.medications where !medication.isCourseFinished {
                scheduled.append(contentsOf: inventoryRequests(for: medication, items: plan.items, now: now))
            }
        }


        return scheduled
            .sorted { $0.date < $1.date }
            .prefix(Self.maxRequests)
            .map(\.request)
    }

    // MARK: - إشعارات الجرعات

    private func medicationRequests(for item: ReminderItem, plan: Plan, now: Date) -> [(date: Date, request: UNNotificationRequest)] {
        let info = plan.medications.first { $0.name == item.title }
        var result: [(Date, UNNotificationRequest)] = []

        if item.time > now {
            let content = UNMutableNotificationContent()
            content.title = motivationalTitle(for: item, plan: plan)
            content.body = doseBody(for: item, info: info, isAlzheimerMode: plan.isAlzheimerMode)
            configure(content, item: item, plan: plan, category: Self.medicationCategory, thread: "medication", kind: "dose")
            applyFamiliarVoice(to: content, item: item, plan: plan)
            result.append((item.time, request(id: "dose", item: item, content: content, date: item.time)))
        }

        // التنبيه التمهيدي (قبل الموعد بربع ساعة): للأدوية المرتبطة بالطعام فقط، هادئ بلا أزرار ولا صوت مرتفع.
        let preAlert = item.time.addingTimeInterval(-15 * 60)
        if let instruction = info?.instruction, [.withFood, .beforeFood, .afterFood, .emptyStomach].contains(instruction), preAlert > now {
            let content = UNMutableNotificationContent()
            content.title = "جرعتك بعد ربع ساعة"
            content.body = "\(item.title) \(instruction.title). " + preparationHint(for: instruction)
            content.sound = nil
            content.interruptionLevel = .passive
            content.threadIdentifier = "medication"
            content.userInfo = ["itemID": item.id.uuidString, "kind": "preAlert"]
            content.attachAppLogo()
            result.append((preAlert, request(id: "pre", item: item, content: content, date: preAlert)))
        }



        // متابعة متكررة في وضع الزهايمر حتى يُضغط «أخذت الدواء»؛ تُلغى تلقائياً عند التأكيد لأن المزامنة تعيد البناء.
        if plan.isAlzheimerMode {
            for (index, minutes) in AgentSupervisor.shared.policy.simplifiedFollowUpMinutes.enumerated() {

                let date = item.time.addingTimeInterval(Double(minutes) * 60)
                guard date > now else { continue }
                let content = UNMutableNotificationContent()
                content.title = "لم تأخذ دواءك بعد"
                content.body = "\(pillDescription(for: item, info: info)) لا تزال في انتظارك. اضغط «أخذت الدواء» عند تناولها."
                configure(content, item: item, plan: plan, category: Self.medicationCategory, thread: "medication", kind: "followup")
                result.append((date, request(id: "followup\(index)", item: item, content: content, date: date)))
            }
        }
        return result
    }

    /// المنبه العاطفي في وضع الزهايمر: صوت القريب المسجّل بدل الرنة، ووجهه (أو صورة الحبة) مرفقاً بالإشعار،
    /// وعنوان باسمه حتى يرى المريض وجهاً مألوفاً ويسمع صوتاً يحبه.
    private func applyFamiliarVoice(to content: UNMutableNotificationContent, item: ReminderItem, plan: Plan) {
        guard plan.isAlzheimerMode, let asset = plan.familiarAssets[item.title] else { return }
        if let soundName = asset.notificationSoundName {
            content.sound = UNNotificationSound(named: UNNotificationSoundName(soundName))
        }
        if let caregiverName = asset.caregiverName, asset.hasVoice {
            content.title = "رسالة من \(caregiverName): حان وقت الدواء"
        }
        if let imageData = asset.notificationImageData {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("familiar-\(item.id.uuidString).jpg")
            try? imageData.write(to: url)
            if let attachment = try? UNNotificationAttachment(identifier: "familiarFace", url: url) {
                content.attachments = [attachment]
            }
        }
    }

    /// تمهيد عملي قبل الجرعة المرتبطة بالطعام.
    private func preparationHint(for instruction: IntakeInstruction) -> String {
        switch instruction {
        case .withFood, .afterFood: "جهّز وجبة خفيفة أو كوب حليب لتأخذها مع الأكل."
        case .beforeFood: "خذها الآن أو قبل الأكل بقليل، ثم تناول وجبتك."
        case .emptyStomach: "لا تأكل شيئاً حتى تأخذها، ثم انتظر نصف ساعة قبل الطعام."
        default: ""
        }
    }

    /// نص إشعار الجرعة: في وضع الزهايمر وصف بصري بسيط، وإلا اسم الدواء وجرعته وتعليماته.


    private func doseBody(for item: ReminderItem, info: MedicationInfo?, isAlzheimerMode: Bool) -> String {
        if isAlzheimerMode {
            // نصيحة دافئة وقابلة للتنفيذ من الكتالوج: «قبل النوم مباشرة مع كوب ماء».
            let tip = DrugCatalog.patientTip(for: item.title, instruction: info?.instruction ?? .none)
            return "\(pillDescription(for: item, info: info)): \(item.title). \(tip) ثم اضغط «أخذت الدواء»."
        }
        var parts = [item.detail]
        if let instruction = info?.instruction, instruction != .none { parts.append(instruction.title) }
        if item.isCritical { parts.append("دواء حرج، لا تؤخره") }
        return parts.filter { !$0.isEmpty }.joined(separator: " • ")
    }

    /// نص تحفيزي بدل «حان وقت الدواء» الجاف؛ يربط الالتزام بسلسلة الأيام المتتالية حين توجد.
    /// وضع الزهايمر يبقى على النص الثابت والبسيط عمداً، فالوضوح هناك أهم من التنويع.
    private func motivationalTitle(for item: ReminderItem, plan: Plan) -> String {
        guard !plan.isAlzheimerMode else { return "حان وقت الدواء" }
        guard plan.streakDays >= 1 else { return "وقت الدواء: \(item.title)" }
        let day = dayWord(plan.streakDays)
        let templates = [
            "صباح العافية! التزامك بـ\(item.title) يحافظ على استقرار يومك. أنت مستمر منذ \(plan.streakDays) \(day) 🌟",
            "خطوة ممتازة لصحتك! جرعة \(item.title) في وقتها تمنحك يوماً أكثر استقراراً، واستمرارك \(plan.streakDays) \(day) إنجاز حقيقي 💚",
            "لا تزال مستمراً! \(plan.streakDays) \(day) من الالتزام بـ\(item.title) دون انقطاع. استمر 🌿"
        ]
        let index = abs(item.id.uuidString.hashValue) % templates.count
        return templates[index]
    }

    private func dayWord(_ count: Int) -> String {
        switch count {
        case 1: "يوم"
        case 2: "يومين"
        case 3...10: "أيام"
        default: "يوماً"
        }
    }

    // MARK: - متابعة ما بعد الجرعة

    /// يجدول سؤال «كيف تشعر الآن؟» بعد ساعتين من تناول أي جرعة؛ بأزرار بلا كتابة تعمل دون فتح التطبيق.
    func scheduleCheckIn(for item: ReminderItem, after delay: TimeInterval = ReminderScheduler.checkInDelay) {
        NotificationService.shared.schedule(
            id: "\(Self.checkInIdentifierPrefix)\(item.id.uuidString)",
            after: delay,
            title: "كيف تشعر الآن؟",
            body: "مضت مدة على تناولك \(item.title)، أخبرنا كيف تشعر بلمسة واحدة.",
            category: Self.checkInCategory,
            thread: "checkin"
        )
    }

    /// يحوّل استجابة إشعار المتابعة إلى شعور مسجَّل، أو لا شيء إن لم يكن من هذه الفئة.
    static func checkInAction(for response: NotificationResponseInfo) -> (ReminderItem.ID, CheckInFeeling)? {
        guard response.requestIdentifier.hasPrefix(checkInIdentifierPrefix) else { return nil }
        let suffix = response.requestIdentifier.dropFirst(checkInIdentifierPrefix.count)
        guard let id = UUID(uuidString: String(suffix)) else { return nil }
        switch response.actionIdentifier {
        case checkInComfortableAction: return (id, .comfortable)
        case checkInDizzyAction: return (id, .dizzy)
        case checkInStomachAction: return (id, .stomach)
        case checkInTiredAction: return (id, .tired)
        default: return nil
        }
    }

    /// «حبة المساء (الزرقاء)» كما تظهر على شاشة المريض.
    private func pillDescription(for item: ReminderItem, info: MedicationInfo?) -> String {
        "حبة \(item.period.title) (\(info?.color.feminineTitle ?? "البيضاء"))"
    }

    // MARK: - إشعارات المواعيد

    private func appointmentRequests(for item: ReminderItem, plan: Plan, now: Date) -> [(date: Date, request: UNNotificationRequest)] {
        var result: [(Date, UNNotificationRequest)] = []
        let timeText = item.time.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(arabic))
        let placeSuffix = item.location.map { $0.isEmpty ? "" : " في \($0)" } ?? ""

        if item.time > now {
            let content = UNMutableNotificationContent()
            content.title = "موعدك الآن: \(item.title)"
            content.body = "\(item.detail)\(placeSuffix)."
            configure(content, item: item, plan: plan, category: Self.appointmentCategory, thread: "appointment", kind: "appt")
            result.append((item.time, request(id: "appt", item: item, content: content, date: item.time)))
        }

        // قبل الموعد بيوم: تقرير الطبيب جاهز (الالتزام والأعراض والملاحظات) لعرضه في العيادة.
        if let dayBefore = calendar.date(byAdding: .day, value: -1, to: item.time),
           let reportTime = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: dayBefore),
           reportTime > now {
            let content = UNMutableNotificationContent()
            content.title = "تقرير الطبيب جاهز لموعد الغد"
            content.body = "موعد \(item.title) غداً الساعة \(timeText). افتح «ملفي ← تقرير الطبيب» لعرض الالتزام والأعراض والملاحظات أو تصديرها PDF."
            configure(content, item: item, plan: plan, category: Self.appointmentCategory, thread: "appointment", kind: "report")
            result.append((reportTime, request(id: "report", item: item, content: content, date: reportTime)))
        }

        // محرك المواعيد (٣.١): قبل الموعد بيوم للتنسيق، وبـ١٢ ساعة للتحضيرات إن وُجدت، وبساعتين للانطلاق مع زر الطريق.
        let dayBefore = item.time.addingTimeInterval(-24 * 3600)
        if dayBefore > now {
            let content = UNMutableNotificationContent()
            content.title = "موعدك غداً: \(item.title)"
            content.body = "غداً الساعة \(timeText) مع \(item.detail)\(placeSuffix). نسّق مع عائلتك من يرافقك."
            configure(content, item: item, plan: plan, category: Self.appointmentCategory, thread: "appointment", kind: "day")
            result.append((dayBefore, request(id: "day", item: item, content: content, date: dayBefore)))
        }
        if let notes = item.notes?.trimmingCharacters(in: .whitespacesAndNewlines), !notes.isEmpty {
            let halfDay = item.time.addingTimeInterval(-12 * 3600)
            if halfDay > now {
                let content = UNMutableNotificationContent()
                content.title = "تحضيرات موعد \(item.title)"
                content.body = "\(notes). الموعد الساعة \(timeText)."
                configure(content, item: item, plan: plan, category: Self.appointmentCategory, thread: "appointment", kind: "prep")
                result.append((halfDay, request(id: "prep", item: item, content: content, date: halfDay)))
            }
        }
        let twoHours = item.time.addingTimeInterval(-2 * 3600)
        if twoHours > now, item.reminderLeadTime != 2 * 3600 {
            let content = UNMutableNotificationContent()
            content.title = "استعد للانطلاق: \(item.title) بعد ساعتين"
            content.body = "الساعة \(timeText)\(placeSuffix). اضغط «طريقي إلى العيادة» لفتح المسار."
            configure(content, item: item, plan: plan, category: Self.appointmentCategory, thread: "appointment", kind: "depart")
            result.append((twoHours, request(id: "depart", item: item, content: content, date: twoHours)))
        }

        if let lead = item.reminderLeadTime, lead != 24 * 3600 {

            let date = item.time.addingTimeInterval(-lead)
            if date > now {

                let content = UNMutableNotificationContent()
                content.title = "موعد قادم \(leadText(lead))"
                content.body = "\(item.title) مع \(item.detail) الساعة \(timeText)\(placeSuffix)."
                configure(content, item: item, plan: plan, category: Self.appointmentCategory, thread: "appointment", kind: "lead")
                result.append((date, request(id: "lead", item: item, content: content, date: date)))
            }
        }

        // في وضع الزهايمر: تمهيد صباحي بيوم الموعد حتى لا يُفاجأ المريض.
        if plan.isAlzheimerMode,
           let morning = calendar.date(bySettingHour: Self.morningBriefingHour, minute: 0, second: 0, of: item.time),
           morning > now, morning < item.time.addingTimeInterval(-60 * 60) {
            let content = UNMutableNotificationContent()
            content.title = "لديك موعد اليوم"
            content.body = "اليوم \(item.period.adverb) الساعة \(timeText): \(item.title) مع \(item.detail)\(placeSuffix). \(plan.caregiverName) على علم بالموعد."
            configure(content, item: item, plan: plan, category: Self.appointmentCategory, thread: "appointment", kind: "morning")
            result.append((morning, request(id: "morning", item: item, content: content, date: morning)))
        }
        return result
    }

    // MARK: - إشعارات قرب انتهاء الكورس

    /// تذكيران لكل دواء محدد المدة: قبل الانتهاء بثلاثة أيام، وفي يوم الانتهاء نفسه.
    private func courseEndingRequests(for medication: MedicationInfo, now: Date) -> [(date: Date, request: UNNotificationRequest)] {
        guard let endDate = medication.courseEndDate else { return [] }
        var result: [(Date, UNNotificationRequest)] = []

        if let warnDate = calendar.date(byAdding: .day, value: -3, to: endDate), warnDate > now {
            let content = UNMutableNotificationContent()
            content.title = "دواؤك \(medication.name) يقترب من نهايته"
            content.body = "يتبقى ٣ أيام على انتهاء فترة استخدام \(medication.name). راجع الطبيب أو الصيدلية إن احتجت الاستمرار أو إعادة الصرف."
            content.sound = .default
            content.threadIdentifier = "courseEnding"
            content.attachAppLogo()
            result.append((warnDate, courseEndingRequest(id: "courseWarn", medication: medication, content: content, date: warnDate)))
        }

        if endDate > now {
            let content = UNMutableNotificationContent()
            content.title = "انتهت اليوم فترة استخدام \(medication.name)"
            content.body = "إن كنت ما زلت بحاجته، راجع الطبيب لتجديد الوصفة أو إعادة الصرف."
            content.sound = .default
            content.threadIdentifier = "courseEnding"
            content.attachAppLogo()
            result.append((endDate, courseEndingRequest(id: "courseEnd", medication: medication, content: content, date: endDate)))
        }
        return result
    }

    // MARK: - المخزون والصلاحية وإتمام الكورس

    private func inventoryRequests(for medication: MedicationInfo, items: [ReminderItem], now: Date) -> [(date: Date, request: UNNotificationRequest)] {
        var result: [(Date, UNNotificationRequest)] = []
        let doses = items.filter { $0.type == .medication && $0.title == medication.name }
        let perDay = medication.schedule?.minutes.count ?? max(1, Set(doses.filter { calendar.isDateInToday($0.time) }.map(\.id)).count)

        // إعادة الصرف قبل النفاد بيومين (أو عند بقاء ٣ جرعات).
        let status = InventoryStatus.compute(form: medication.dosageForm, initialStock: medication.remainingCount, doseAmount: medication.doseAmount, dosesPerDay: perDay, durationDays: medication.courseEndDate.map { max(1, (calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: $0)).day ?? 0) + 1) }, startDate: now, openedAt: medication.openedAt, calendar: calendar)
        if let warning = status.refillWarningDate, let runOut = status.runOutDate {
            let fire = warning > now ? warning : (runOut > now ? now.addingTimeInterval(60) : nil)
            if let fire, let at = calendar.date(bySettingHour: 10, minute: 0, second: 0, of: fire).map({ $0 > now ? $0 : fire }) {
                let content = UNMutableNotificationContent()
                content.title = "أعد صرف \(medication.name) قبل أن ينفد"
                content.body = "العبوة تنفد \(runOut.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(arabic))) بالمعدل الحالي. أعد الصرف من الصيدلية أو عبر وصفتي، أو اختر «انتهى العلاج» إن لم تحتج جرعات أخرى."
                content.sound = NotificationService.sound(for: preferredTone)
                content.threadIdentifier = "refill"
                content.categoryIdentifier = Self.refillCategory
                content.attachAppLogo()
                result.append((at, courseEndingRequest(id: "refill", medication: medication, content: content, date: at)))
            }
        }

        // القطرات: إتلاف العبوة بعد ٢٨ يوماً من الفتح.
        if let discard = medication.discardDate, discard > now {
            let content = UNMutableNotificationContent()
            content.title = "انتهت صلاحية عبوة \(medication.name)"
            content.body = "مضى ٢٨ يوماً على فتح القطرة؛ أتلف العبوة حتى لو تبقى فيها سائل واستخدم عبوة جديدة."
            content.sound = NotificationService.sound(for: preferredTone)
            content.threadIdentifier = "refill"
            content.attachAppLogo()
            result.append((discard, courseEndingRequest(id: "discard", medication: medication, content: content, date: discard)))
        }

        // تهنئة إتمام الخطة العلاجية: بعد آخر جرعة في اليوم الأخير بنصف ساعة.
        if let endDate = medication.courseEndDate,
           let lastDose = doses.filter({ calendar.isDate($0.time, inSameDayAs: endDate) }).map(\.time).max(),
           lastDose.addingTimeInterval(30 * 60) > now {
            let content = UNMutableNotificationContent()
            content.title = "🎉 أتممت خطة علاج \(medication.name)"
            content.body = "أحسنت! اكتملت مدة العلاج التي حددها الطبيب. سيتوقف التذكير تلقائياً، وراجع الطبيب إن احتجت الاستمرار."
            content.sound = NotificationService.sound(for: preferredTone)
            content.threadIdentifier = "courseEnding"
            content.attachAppLogo()
            result.append((lastDose.addingTimeInterval(30 * 60), courseEndingRequest(id: "completed", medication: medication, content: content, date: lastDose.addingTimeInterval(30 * 60))))
        }
        return result
    }

    private var preferredTone: NotificationTone { NotificationService.shared.preferredTone }

    /// معرّف إشعار إعادة الصرف لدواء: «reminder.refill.<اسم الدواء>».
    private static let refillIdentifierPrefix = "\(identifierPrefix)refill."

    private func courseEndingRequest(id suffix: String, medication: MedicationInfo, content: UNNotificationContent, date: Date) -> UNNotificationRequest {

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: "\(Self.identifierPrefix)\(suffix).\(medication.id)", content: content, trigger: trigger)
    }

    private func leadText(_ lead: TimeInterval) -> String {
        switch lead {
        case 60 * 60: "بعد ساعة"
        case 2 * 60 * 60: "بعد ساعتين"
        case 24 * 60 * 60: "غداً"
        default: "بعد \(Int(lead / 60)) دقيقة"
        }
    }

    // MARK: - أدوات البناء

    private func configure(_ content: UNMutableNotificationContent, item: ReminderItem, plan: Plan, category: String, thread: String, kind: String) {
        // الصوت الحرج يحتاج استحقاقاً خاصاً من Apple وبدونه يصل الإشعار صامتاً؛ لذا تُستخدم نغمة الإعدادات للجميع.
        content.sound = NotificationService.sound(for: plan.tone)
        content.interruptionLevel = plan.timeSensitive ? .timeSensitive : .active
        content.categoryIdentifier = category
        content.threadIdentifier = thread
        content.userInfo = ["itemID": item.id.uuidString, "kind": kind]
        // شعار التطبيق كصورة مرفقة ليظهر بوضوح في شاشة القفل مع كل تذكير.
        content.attachAppLogo()
    }

    private func request(id suffix: String, item: ReminderItem, content: UNNotificationContent, date: Date) -> UNNotificationRequest {
        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: "\(Self.identifierPrefix)\(suffix).\(item.id.uuidString)", content: content, trigger: trigger)
    }

    // MARK: - الاستجابة

    /// يحوّل استجابة الإشعار إلى إجراء على العنصر، أو لا شيء إن لم يكن إشعار تذكير.
    static func action(for response: NotificationResponseInfo) -> ReminderNotificationAction? {
        guard response.requestIdentifier.hasPrefix(identifierPrefix) else { return nil }
        let parts = response.requestIdentifier.split(separator: ".")
        guard parts.count == 3, let id = UUID(uuidString: String(parts[2])) else { return nil }
        switch response.actionIdentifier {
        case takenAction: return .taken(id)
        case snoozeAction: return .snooze(id)
        case snoozeHourAction: return .snoozeHour(id)

        case skipAction: return .skip(id)
        case directionsAction: return .directions(id)
        case UNNotificationDefaultActionIdentifier: return .open(id)
        default: return nil
        }
    }

    /// يحوّل زر إشعار إعادة الصرف إلى خيار المستخدم، أو لا شيء إن لم يكن إشعار إعادة صرف.
    static func refillAction(for response: NotificationResponseInfo) -> RefillNotificationAction? {
        guard response.requestIdentifier.hasPrefix(refillIdentifierPrefix) else { return nil }
        let name = String(response.requestIdentifier.dropFirst(refillIdentifierPrefix.count))
        guard !name.isEmpty else { return nil }
        switch response.actionIdentifier {
        case refillNowAction: return .refill(medicationName: name)
        case courseFinishedAction: return .courseFinished(medicationName: name)
        default: return nil
        }
    }
}
