import Foundation
import Observation

// MARK: - الوكلاء الخاضعون للإشراف

/// الوكلاء الأذكياء في التطبيق كما يراها المشرف: لكل واحد دور محدد ومسؤوليات ومدخلات ومخرجات.
enum SupervisedAgent: String, CaseIterable, Identifiable, Codable {
    case careAgent
    case scheduleAdvisor
    case drugLookup
    case insights
    case reminders
    case safeZone
    case familyCoordinator
    case doctorReport
    case hydration
    case medicationResponse
    case appHealth
    case notifications

    var id: Self { self }

    var title: String {
        switch self {
        case .careAgent: "وكيل الرعاية (المترجم الصوتي)"
        case .scheduleAdvisor: "محرك الجدولة الذكية"
        case .drugLookup: "التعرف الذكي على الدواء"
        case .insights: "مساعد الرعاية الذكي (الأنماط)"
        case .reminders: "مجدول التذكيرات"
        case .safeZone: "مراقب النطاق الآمن"
        case .familyCoordinator: "منسق العائلة"
        case .doctorReport: "مُعدّ تقرير الطبيب"
        case .hydration: "مذكّر شرب الماء"
        case .medicationResponse: "المقيّم الدوائي (الاستجابة للعلاج)"
        case .appHealth: "مراقب التطبيق (وكيل المطور)"
        case .notifications: "منسق الإشعارات (حسب حالة المستخدم)"
        }
    }

    var symbolName: String {
        switch self {
        case .careAgent: "waveform.and.mic"
        case .scheduleAdvisor: "brain.head.profile"
        case .drugLookup: "sparkle.magnifyingglass"
        case .insights: "chart.line.uptrend.xyaxis"
        case .reminders: "bell.badge.fill"
        case .safeZone: "location.viewfinder"
        case .familyCoordinator: "person.3.fill"
        case .doctorReport: "doc.text.fill"
        case .hydration: "drop.fill"
        case .medicationResponse: "stethoscope"
        case .appHealth: "ladybug.fill"
        case .notifications: "bell.and.waves.left.and.right.fill"
        }
    }

    /// الدور في جملة واحدة.
    var role: String {
        switch self {
        case .careAgent: "يستمع لكلام المريض العفوي، يفهم نبرته وشكواه وسؤاله، يجيبه بصوت دافئ، ويبلغ العائلة بملخص مرتب."
        case .scheduleAdvisor: "يقترح أوقات الجرعات حسب روتين المريض وطريقة التناول، ويفحص التعارضات والازدواجية الدوائية."
        case .drugLookup: "يتعرف على المادة الفعالة وفئة الدواء من اسمه التجاري (كتالوج محلي، ذكاء الجهاز، ثم RxNorm)."
        case .insights: "يحلل أنماط الالتزام والتأخر والتأجيل ويقترح تعديلات مع نصائح رعاية."
        case .reminders: "يبني إشعارات الجرعات والمواعيد والمتابعة، بصوت القريب في الوضع المبسّط."
        case .safeZone: "يراقب موقع المريض ويميّز بين الخروج برفقة قريب، والحذر، والطوارئ."
        case .familyCoordinator: "يوزّع تنبيهات التأخر على الأقرب أولاً، يسأل من يرافق الموعد، ويرسل النشرة المسائية ويرصد الأسئلة المتكررة."
        case .doctorReport: "يجمع الالتزام والأعراض والقياسات والملاحظات في تقرير للطبيب قبل الموعد بيوم."
        case .hydration: "يوزّع تذكيرات شرب الماء على ساعات اليقظة مع نصيحة توعوية."
        case .medicationResponse: "يقيّم استجابة المريض للعلاج من شعوره بعد كل جرعة والتزامه وفئة الدواء، ويحكم على تحمّل كل دواء ويُصعّد للطبيب والعائلة عند الحاجة."
        case .appHealth: "يلتقط الانهيارات والأخطاء والأعطال الصامتة، يشخّصها ويقترح إصلاحها، ويحفظ سجل المطور ويرفع التقارير إلى حساب المطور."
        case .notifications: "يقرر متى وكيف يصل كل إشعار حسب حالة المستخدم واستخدامه للتطبيق: تنبيه تمهيدي، متابعات، ساعات هدوء، وملخص لغير العاجل ضمن قيود المشرف."
        }
    }

    var responsibilities: [String] {
        switch self {
        case .careAgent: ["تحويل الكلام إلى نص على الجهاز", "تقدير النبرة من الكلمات والإيقاع وشدة الصوت", "فصل العرض الطبي عن الطلب العاطفي", "ربط العرض بدواء أُخذ مؤخراً", "الرد الفوري من جدول اليوم وخطط العائلة"]
        case .scheduleAdvisor: ["تطبيع الاسم إلى المادة الفعالة", "ربط الجرعات بالوجبات والنوم", "إزاحة الأوقات عند التعارض", "تجميد الجدولة عند التعارض الحرج", "كشف نفس المادة الفعالة أو الفئة"]
        case .drugLookup: ["مطابقة الكتالوج المحلي", "التعرف بنموذج Apple Intelligence", "الرجوع إلى RxNorm للأسماء اللاتينية", "تعلّم الأدوية الجديدة بعد قبول المستخدم"]
        case .insights: ["رصد التأخر المتكرر لدواء", "رصد التفويت في فترة معيّنة", "اقتراح إزاحة الجرعة أو توسيع النطاق", "نصائح رعاية مناسبة للحالة"]
        case .reminders: ["إشعار لكل جرعة ضمن حد النظام (٦٤)", "متابعة متكررة في الوضع المبسّط", "تنبيه مسبق للمواعيد وتقرير الطبيب", "صوت القريب وصورته في الإشعار"]
        case .safeZone: ["طوق أخضر وأحمر حول المنزل", "كشف المرافقة من مواقع الشركاء", "تقدير الحركة (مشي/مركبة) والبطارية", "تنبيه الشركاء وشاشة العودة للبيت"]
        case .familyCoordinator: ["تنبيه الأقرب أولاً عند تأخر الجرعة", "بطاقة «من يرافقه؟» لكل موعد جديد", "النشرة المسائية في التاسعة", "تنبيه القريب الذي يُسأل عنه كثيراً"]
        case .doctorReport: ["نسبة الالتزام وأسوأ فترة", "الأعراض بعد الجرعات والبطاقة اليومية", "الربط السياقي للملاحظات بالأدوية والنوم", "ملخص إنجليزي وPDF"]
        case .hydration: ["توزيع التذكيرات بين الاستيقاظ والنوم", "نصيحة اليوم", "تسجيل الأكواب"]
        case .medicationResponse: ["نسبة الشعور غير المريح بعد كل دواء", "ربط الشعور بفئة الدواء من الكتالوج", "اتجاه التحمّل أسبوعاً بأسبوع", "خطر السقوط لكبار السن", "حكم عام وتوصيات غير تنفيذية", "تقييم فوري بعد كل تسجيل"]
        case .appHealth: ["التقاط الانهيارات والأخطاء غير المعالَجة", "رصد انهيار الجلسة السابقة", "تسجيل أعطال الخدمات الصامتة", "تشخيص واقتراح الإصلاح", "رفع التقارير إلى حساب المطور", "شاشة سجل الأخطاء والإصلاحات"]
        case .notifications: ["خطة بأربعة أوضاع حسب الحالة والاستخدام", "تنبيه تمهيدي ومتابعات ضمن حد المشرف", "ساعات هدوء من روتين النوم", "ملخص لغير العاجل بساعة النشاط", "سقف يومي وتصعيد عند الخمول", "تعلّم ساعات النشاط وسرعة الاستجابة"]
        }
    }
}

// MARK: - سجل النشاط

/// نتيجة إجراء قام به وكيل، كما يسجّلها المشرف لتقييم الجودة.
enum AgentOutcome: String, Codable, CaseIterable {
    /// أنتج الوكيل مخرجاً وقبله المستخدم أو أثبتت صحته لاحقاً.
    case accepted
    /// أنتج مخرجاً وعدّله المستخدم أو تجاهله.
    case overridden
    /// لم يستطع الوكيل إنتاج مخرج مفيد.
    case failed
    /// مخرج معلوماتي بلا حكم بعد.
    case info

    var title: String {
        switch self {
        case .accepted: "مقبول"
        case .overridden: "عُدّل"
        case .failed: "تعذّر"
        case .info: "معلومة"
        }
    }
}

struct AgentLogEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let agent: SupervisedAgent
    let date: Date
    let action: String
    let outcome: AgentOutcome
    var detail: String?
    /// قيمة رقمية اختيارية (ثقة، دقائق تأخر، عدد…).
    var value: Double?

    init(id: UUID = UUID(), agent: SupervisedAgent, date: Date = .now, action: String, outcome: AgentOutcome, detail: String? = nil, value: Double? = nil) {
        self.id = id
        self.agent = agent
        self.date = date
        self.action = action
        self.outcome = outcome
        self.detail = detail
        self.value = value
    }
}

// MARK: - السياسات القابلة للتصحيح

/// المعايير التي يضبطها المشرف ويقرؤها الوكلاء؛ تغييرها يصحّح سلوك الوكيل دون تغيير الكود.
struct SupervisorPolicy: Codable, Equatable {
    /// بعد كم دقيقة تُعدّ الجرعة متأخرة (التنبيهات وبطاقات الشركاء).
    var overdueGraceMinutes = 15
    /// عدد مرات السؤال عن الشخص نفسه في ساعة قبل تنبيهه.
    var repeatQuestionThreshold = 5
    /// الحد الأدنى لثقة التعرف على الدواء بذكاء الجهاز.
    var drugLookupMinConfidence = 50
    /// تطبيق الأوقات المقترحة تلقائياً في شاشة الإضافة.
    var autoApplySuggestedTimes = true
    /// فواصل المتابعة بعد الجرعة في الوضع المبسّط (دقائق).
    var simplifiedFollowUpMinutes = [10, 20, 30]
    /// عدد الأيام التي يغطيها تحليل الأنماط.
    var insightsLookbackDays = 14
    /// حساسية وكيل الرعاية للنبرة: ١ (هادئ) إلى ٣ (حساس جداً).
    var careAgentToneSensitivity = 2
    /// مهلة الآخرين بعد تنبيه الأقرب بتأخر الجرعة (دقائق).
    var nearestFirstDelayMinutes = 10
    /// أقل عدد متابعات بعد الجرعة قبل أن يحكم المقيّم الدوائي على تحمّل الدواء.
    var responseMinCheckIns = 3
    /// قيود منسق الإشعارات: سقف غير العاجل يومياً، ساعات الهدوء، أقصى عدد متابعات، وساعات الخمول قبل التصعيد.
    var notificationsDailyCap = 8
    var notificationsQuietHours = true
    var notificationsMaxFollowUps = 3
    var notificationsInactiveEscalationHours = 12

    static let standard = SupervisorPolicy()

    init() {}

    /// فك ترميز متسامح: السياسة المحفوظة قبل إضافة حقل جديد تبقى صالحة وتأخذ القيمة الافتراضية له.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let standard = SupervisorPolicy()
        overdueGraceMinutes = try container.decodeIfPresent(Int.self, forKey: .overdueGraceMinutes) ?? standard.overdueGraceMinutes
        repeatQuestionThreshold = try container.decodeIfPresent(Int.self, forKey: .repeatQuestionThreshold) ?? standard.repeatQuestionThreshold
        drugLookupMinConfidence = try container.decodeIfPresent(Int.self, forKey: .drugLookupMinConfidence) ?? standard.drugLookupMinConfidence
        autoApplySuggestedTimes = try container.decodeIfPresent(Bool.self, forKey: .autoApplySuggestedTimes) ?? standard.autoApplySuggestedTimes
        simplifiedFollowUpMinutes = try container.decodeIfPresent([Int].self, forKey: .simplifiedFollowUpMinutes) ?? standard.simplifiedFollowUpMinutes
        insightsLookbackDays = try container.decodeIfPresent(Int.self, forKey: .insightsLookbackDays) ?? standard.insightsLookbackDays
        careAgentToneSensitivity = try container.decodeIfPresent(Int.self, forKey: .careAgentToneSensitivity) ?? standard.careAgentToneSensitivity
        nearestFirstDelayMinutes = try container.decodeIfPresent(Int.self, forKey: .nearestFirstDelayMinutes) ?? standard.nearestFirstDelayMinutes
        responseMinCheckIns = try container.decodeIfPresent(Int.self, forKey: .responseMinCheckIns) ?? standard.responseMinCheckIns
        notificationsDailyCap = try container.decodeIfPresent(Int.self, forKey: .notificationsDailyCap) ?? standard.notificationsDailyCap
        notificationsQuietHours = try container.decodeIfPresent(Bool.self, forKey: .notificationsQuietHours) ?? standard.notificationsQuietHours
        notificationsMaxFollowUps = try container.decodeIfPresent(Int.self, forKey: .notificationsMaxFollowUps) ?? standard.notificationsMaxFollowUps
        notificationsInactiveEscalationHours = try container.decodeIfPresent(Int.self, forKey: .notificationsInactiveEscalationHours) ?? standard.notificationsInactiveEscalationHours
    }
}

// MARK: - التقييم

/// حكم المشرف على وكيل واحد: مقاييسه، درجته، المشكلات المرصودة، والتصحيحات المقترحة.
struct AgentReview: Identifiable, Equatable {
    struct Metric: Equatable, Identifiable {
        var id: String { title }
        let title: String
        let value: String
        /// `nil` عندما لا يوجد حكم؛ وإلا هل القيمة جيدة.
        var isGood: Bool?
        /// مفتاح يطابق معيار الجودة في ملف التعليمات، وقيمته الرقمية للمقارنة.
        var key: String? = nil
        var number: Double? = nil
    }

    /// مقارنة مقياس فعلي بمعيار من ملف التعليمات.
    struct Compliance: Equatable, Identifiable {
        var id: String { target.key }
        let target: AgentInstructions.QualityTarget
        /// القيمة الفعلية؛ `nil` عندما لا تكفي البيانات.
        let actual: Double?
        var isMet: Bool? { actual.map(target.isMet) }
    }


    struct Correction: Equatable, Identifiable {
        let id: String
        let title: String
        let rationale: String
        /// التغيير الذي يُطبَّق على السياسة.
        let apply: (inout SupervisorPolicy) -> Void

        static func == (lhs: Correction, rhs: Correction) -> Bool { lhs.id == rhs.id }
    }

    var id: SupervisedAgent { agent }
    let agent: SupervisedAgent
    /// من ٠ إلى ١٠٠؛ `nil` عندما لا تكفي البيانات.
    let score: Int?
    let metrics: [Metric]
    let issues: [String]
    let corrections: [Correction]
    let activityCount: Int
    /// ملف التعليمات الذي راجعه المشرف، ونتيجة مقارنة الأداء بمعاييره.
    var instructions: AgentInstructions? = nil
    var compliance: [Compliance] = []


    var status: (title: String, isHealthy: Bool) {
        guard let score else { return ("بيانات غير كافية", true) }
        if score >= 80 { return ("يعمل بجودة عالية", true) }
        if score >= 60 { return ("يحتاج ضبطاً", false) }
        return ("يحتاج تصحيحاً", false)
    }
}

/// ما يحتاجه المشرف من حالة التطبيق لتقييم الوكلاء.
struct SupervisorInput {
    var home: HomeModel
    var insights: InsightsAgent?
    var zoneEvents: [ZoneEvent] = []
    var careEvents: [CareFeedEvent] = []
    var doseCheckIns: [DoseCheckIn] = []
    var dailyCheckIns: [DailyCheckIn] = []
    var profile: MedicalProfile? = nil
    var appointments: [ReminderItem] { home.items.filter { $0.type == .appointment } }
    var now: Date = .now
}

// MARK: - المشرف

/// وكيل مشرف على بقية الوكلاء: يعرّف دور كل وكيل، يسجّل أعمالهم، يحلل بياناتهم ونتائجهم، ويصحّح معاييرهم
/// (السياسات) ليكون عملهم أدق وأعلى جودة. يعمل بالكامل على الجهاز.
@Observable
final class AgentSupervisor {
    static let shared = AgentSupervisor()

    private(set) var entries: [AgentLogEntry] = [] {
        didSet { persistEntries() }
    }
    var policy: SupervisorPolicy {
        didSet { persistPolicy() }
    }
    /// التصحيحات التي طُبّقت (معرّف التصحيح ← تاريخه).
    private(set) var appliedCorrections: [String: Date] = [:] {

        didSet { persistApplied() }
    }

    private let defaults: UserDefaults
    private let entriesKey = "jorah.supervisor.log"
    private let policyKey = "jorah.supervisor.policy"
    private let appliedKey = "jorah.supervisor.applied"
    private static let maxEntries = 600

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: entriesKey), let saved = try? JSONDecoder().decode([AgentLogEntry].self, from: data) {
            entries = saved
        }
        if let data = defaults.data(forKey: policyKey), let saved = try? JSONDecoder().decode(SupervisorPolicy.self, from: data) {
            policy = saved
        } else {
            policy = .standard
        }
        if let data = defaults.data(forKey: appliedKey), let saved = try? JSONDecoder().decode([String: Date].self, from: data) {
            appliedCorrections = saved
        }
    }

    // MARK: التسجيل

    func log(_ agent: SupervisedAgent, _ action: String, outcome: AgentOutcome = .info, detail: String? = nil, value: Double? = nil) {
        entries.insert(AgentLogEntry(agent: agent, action: action, outcome: outcome, detail: detail, value: value), at: 0)
        if entries.count > Self.maxEntries { entries.removeLast(entries.count - Self.maxEntries) }
    }

    func entries(for agent: SupervisedAgent, days: Int = 30, now: Date = .now) -> [AgentLogEntry] {
        let start = now.addingTimeInterval(-Double(days) * 86400)
        return entries.filter { $0.agent == agent && $0.date >= start }
    }

    func applyCorrection(_ correction: AgentReview.Correction) {
        var updated = policy
        correction.apply(&updated)
        policy = updated
        appliedCorrections[correction.id] = .now
        log(.familyCoordinator, "طُبّق تصحيح: \(correction.title)", outcome: .info)
    }

    func resetPolicy() {
        policy = .standard
        appliedCorrections = [:]
    }

    private func persistEntries() {
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: entriesKey) }
    }

    private func persistPolicy() {
        if let data = try? JSONEncoder().encode(policy) { defaults.set(data, forKey: policyKey) }
    }

    private func persistApplied() {
        if let data = try? JSONEncoder().encode(appliedCorrections) { defaults.set(data, forKey: appliedKey) }
    }


    // MARK: التحليل

    /// يقيّم كل الوكلاء من سجل النشاط وبيانات التطبيق، ويقارن كلاً منهم بملف تعليماته.
    func review(_ input: SupervisorInput) -> [AgentReview] {
        let files = AgentInstructions.loadAll()
        return SupervisedAgent.allCases.map { agent in
            var result = review(agent, input: input)
            guard let file = files[agent] else { return result }
            result.instructions = file
            result.compliance = file.qualityTargets.map { target in
                let actual = result.metrics.first { $0.key == target.key }?.number
                return AgentReview.Compliance(target: target, actual: actual)
            }
            // كل معيار في ملف التعليمات لم يتحقق يُضاف كملاحظة إشرافية.
            var updatedIssues = result.issues
            for item in result.compliance where item.isMet == false {
                let actual = item.actual.map { $0.truncatingRemainder(dividingBy: 1) == 0 ? "\(Int($0))" : String(format: "%.1f", $0) } ?? "—"
                updatedIssues.append("لم يتحقق معيار «\(item.target.title)»: الفعلي \(actual) والمطلوب \(item.target.thresholdText).")
            }
            return AgentReview(agent: result.agent, score: result.score, metrics: result.metrics, issues: updatedIssues, corrections: result.corrections, activityCount: result.activityCount, instructions: file, compliance: result.compliance)
        }
    }

    /// مراجعة توزيع المهام بين الوكلاء من ملفات تعليماتهم: التداخل، التسليم المكسور، والوكلاء بلا تعليمات.
    func distributionReview() -> TaskDistributionReview {
        TaskDistributionReview.build(from: AgentInstructions.loadAll())
    }


    /// درجة الصحة العامة: متوسط درجات الوكلاء التي تملك بيانات.
    func overallScore(_ reviews: [AgentReview]) -> Int? {
        let scores = reviews.compactMap(\.score)
        guard !scores.isEmpty else { return nil }
        return scores.reduce(0, +) / scores.count
    }

    private func review(_ agent: SupervisedAgent, input: SupervisorInput) -> AgentReview {
        let log = entries(for: agent, now: input.now)
        var metrics: [AgentReview.Metric] = []
        var issues: [String] = []
        var corrections: [AgentReview.Correction] = []
        var score: Int?

        let calendar = Calendar.current
        let start = input.now.addingTimeInterval(-30 * 86400)
        let doses = input.home.items.filter { $0.type == .medication && $0.time >= start && $0.time <= input.now }
        let takenDoses = doses.filter { $0.status == .taken }

        func rate(_ numerator: Int, _ denominator: Int) -> Int? {
            denominator == 0 ? nil : Int((Double(numerator) / Double(denominator) * 100).rounded())
        }

        switch agent {
        case .scheduleAdvisor:
            let suggestions = log.filter { $0.action.hasPrefix("اقتراح") }
            let accepted = suggestions.filter { $0.outcome == .accepted }.count
            let acceptance = rate(accepted, suggestions.count)
            metrics.append(.init(title: "اقتراحات الأوقات", value: "\(suggestions.count)"))
            if let acceptance { metrics.append(.init(title: "قبول الاقتراح كما هو", value: "\(acceptance)٪", isGood: acceptance >= 60, key: "acceptance", number: Double(acceptance))) }
            // الدقة الفعلية: هل الأوقات المقترحة تُؤخذ في وقتها؟
            let delays = takenDoses.compactMap(\.delayMinutes).map { max(0, $0) }
            if !delays.isEmpty {
                let average = Int(delays.reduce(0, +) / Double(delays.count))
                metrics.append(.init(title: "متوسط التأخر عن الوقت المقترح", value: "\(average) د", isGood: average <= 30, key: "averageDelay", number: Double(average)))
                if average > 45 {
                    issues.append("الجرعات تُؤخذ متأخرة في المتوسط \(average) دقيقة؛ الأوقات المقترحة قد لا تطابق روتين المريض الفعلي.")
                }
            }
            let byPeriod = Dictionary(grouping: doses.filter { $0.status != .taken }, by: \.period)
            if let worst = byPeriod.max(by: { $0.value.count < $1.value.count }), worst.value.count >= 3, doses.count >= 8 {
                issues.append("أكثر الجرعات تفويتاً في فترة \(worst.key.title) (\(worst.value.count)).")
            }
            if let acceptance, acceptance < 40, suggestions.count >= 4 {
                issues.append("المستخدم يعدّل الاقتراح غالباً؛ يُفضَّل عدم استبدال أوقاته تلقائياً.")
                corrections.append(.init(id: "schedule.noAutoApply", title: "إيقاف التطبيق التلقائي للاقتراح", rationale: "الاقتراح يُقبل كما هو في أقل من ٤٠٪ من الحالات.") { $0.autoApplySuggestedTimes = false })
            } else if !policy.autoApplySuggestedTimes, let acceptance, acceptance >= 70 {
                corrections.append(.init(id: "schedule.autoApply", title: "إعادة التطبيق التلقائي للاقتراح", rationale: "الاقتراح يُقبل كما هو في \(acceptance)٪ من الحالات.") { $0.autoApplySuggestedTimes = true })
            }
            if suggestions.count + delays.count > 0 {
                var value = 70
                if let acceptance { value = acceptance }
                if !delays.isEmpty { value = (value + (delays.reduce(0, +) / Double(delays.count) <= 30 ? 90 : 50)) / 2 }
                score = value
            }

        case .drugLookup:
            let lookups = log.filter { $0.action.hasPrefix("تعرف") }
            let accepted = lookups.filter { $0.outcome == .accepted }.count
            let failed = lookups.filter { $0.outcome == .failed }.count
            metrics.append(.init(title: "محاولات التعرف", value: "\(lookups.count)"))
            if let acceptance = rate(accepted, lookups.count - failed) { metrics.append(.init(title: "قبول النتيجة", value: "\(acceptance)٪", isGood: acceptance >= 70, key: "acceptance", number: Double(acceptance))) }
            if let failRate = rate(failed, lookups.count) { metrics.append(.init(title: "تعذّر التعرف", value: "\(failRate)٪", isGood: failRate <= 30, key: "failureRate", number: Double(failRate))) }
            let confidences = lookups.compactMap(\.value)
            if !confidences.isEmpty {
                metrics.append(.init(title: "متوسط الثقة", value: "\(Int(confidences.reduce(0, +) / Double(confidences.count)))"))
            }
            let learned = DrugCatalog.learnedEntries
            let official = learned.filter { $0.source != nil }.count
            let unverifiedClass = learned.filter { $0.isClassVerified == false }.count
            metrics.append(.init(title: "الأدوية المتعلَّمة", value: "\(learned.count)"))
            if let officialShare = rate(official, learned.count) { metrics.append(.init(title: "منها بمصدر رسمي موثّق", value: "\(officialShare)٪", isGood: officialShare >= 80, key: "officialShare", number: Double(officialShare))) }
            metrics.append(.init(title: "بفئة غير محددة", value: "\(unverifiedClass)", isGood: unverifiedClass <= 2, key: "unverifiedClass", number: Double(unverifiedClass)))
            let autoLearned = log.filter { $0.action.hasPrefix("تعرف تلقائي") && $0.outcome == .accepted }.count
            metrics.append(.init(title: "أُضيفت تلقائياً عند الجدولة", value: "\(autoLearned)"))
            if unverifiedClass >= 3 { issues.append("\(unverifiedClass) أدوية متعلَّمة بلا فئة موثّقة؛ تعارضاتها لا تُحسب. اطلب من الصيدلي تأكيد فئتها.") }
            if let officialShare = rate(official, learned.count), officialShare < 80, learned.count >= 3 { issues.append("بعض التعريفات المتعلَّمة بلا مصدر رسمي مسجل (أُضيفت قبل اعتماد المصادر)؛ يُفضَّل إعادة التحقق منها.") }
            let rejectedLowConfidence = lookups.filter { $0.outcome == .overridden && ($0.value ?? 100) < 70 }.count
            if rejectedLowConfidence >= 2 && policy.drugLookupMinConfidence < 70 {
                issues.append("نتائج بثقة أقل من ٧٠ رُفضت \(rejectedLowConfidence) مرات.")
                corrections.append(.init(id: "lookup.confidence70", title: "رفع حد الثقة إلى ٧٠", rationale: "النتائج الضعيفة تُرفض غالباً؛ رفع الحد يقلل الاقتراحات الخاطئة.") { $0.drugLookupMinConfidence = 70 })
            }
            if failed >= 3 && failed > accepted {
                issues.append("التعرف يفشل أكثر مما ينجح؛ تحقق من اتصال الإنترنت لقاعدة RxNorm أو توفر Apple Intelligence.")
            }
            if lookups.count >= 2 { score = rate(accepted, lookups.count) }

        case .careAgent:
            let analyses = log.filter { $0.action == "تحليل كلام" }
            let understood = analyses.filter { $0.outcome == .accepted }.count
            let urgent = analyses.filter { ($0.detail ?? "").contains("عاجل") }.count
            metrics.append(.init(title: "رسائل محلّلة", value: "\(analyses.count)"))
            if let comprehension = rate(understood, analyses.count) { metrics.append(.init(title: "فُهم منها عرض أو سؤال", value: "\(comprehension)٪", isGood: comprehension >= 60, key: "comprehension", number: Double(comprehension))) }
            if analyses.count > 0 { metrics.append(.init(title: "عاجلة", value: "\(urgent)", isGood: urgent <= max(1, analyses.count / 4), key: "urgentShare", number: Double(urgent * 100 / analyses.count))) }
            let failures = log.filter { $0.action == "تعرف على الكلام" && $0.outcome == .failed }.count
            metrics.append(.init(title: "تعذّر فهم الكلام", value: "\(failures)", isGood: failures <= 2, key: "speechFailures", number: Double(failures)))
            if analyses.count >= 4, let comprehension = rate(understood, analyses.count), comprehension < 50 {
                issues.append("أكثر من نصف الرسائل لم يُستخرج منها عرض أو سؤال؛ قد يحتاج المعجم لتوسيع أو الصوت أوضح.")
            }
            if analyses.count >= 6, urgent * 2 > analyses.count {
                issues.append("نسبة الحالات العاجلة مرتفعة (\(urgent) من \(analyses.count))؛ قد تكون الحساسية عالية.")
                if policy.careAgentToneSensitivity > 1 {
                    corrections.append(.init(id: "care.lowerSensitivity", title: "خفض حساسية النبرة", rationale: "تقليل الإنذارات العاجلة غير الضرورية للعائلة.") { $0.careAgentToneSensitivity -= 1 })
                }
            }
            let repeats = log.filter { $0.action == "تنبيه تكرار سؤال" }.count
            if repeats >= 3, policy.repeatQuestionThreshold < 8 {
                issues.append("تنبيهات تكرار السؤال كثيرة (\(repeats))؛ قد تزعج القريب.")
                corrections.append(.init(id: "care.repeat8", title: "رفع حد تكرار السؤال إلى ٨", rationale: "تنبيه القريب فقط عند تكرار ملحوظ.") { $0.repeatQuestionThreshold = 8 })
            }
            if analyses.count >= 2 { score = rate(understood, analyses.count) }

        case .insights:
            let generated = log.filter { $0.action == "رصد نمط" }.count
            let applied = log.filter { $0.action == "تطبيق توصية" }.count
            let dismissed = log.filter { $0.action == "تجاهل توصية" }.count
            metrics.append(.init(title: "أنماط مرصودة", value: "\(generated)"))
            metrics.append(.init(title: "توصيات طُبّقت", value: "\(applied)", isGood: applied >= dismissed || applied == 0 && dismissed == 0))
            metrics.append(.init(title: "توصيات تُجوهلت", value: "\(dismissed)"))
            if let applyRate = rate(applied, applied + dismissed) { metrics.append(.init(title: "نسبة التطبيق", value: "\(applyRate)٪", isGood: applyRate >= 40, key: "applyRate", number: Double(applyRate))) }
            if let insights = input.insights { metrics.append(.init(title: "رسائل المساعد", value: "\(insights.messages.count)")) }
            if dismissed >= 3 && dismissed > applied * 2 {
                issues.append("التوصيات تُتجاهل أكثر مما تُطبَّق؛ يُفضَّل تحليل أطول قبل الاقتراح.")
                if policy.insightsLookbackDays < 28 {
                    corrections.append(.init(id: "insights.lookback28", title: "توسيع نافذة التحليل إلى ٢٨ يوماً", rationale: "أنماط أكثر استقراراً قبل اقتراح التعديل.") { $0.insightsLookbackDays = 28 })
                }
            }
            if applied + dismissed >= 2 { score = rate(applied, applied + dismissed) }

        case .reminders:
            let total = doses.count
            let onTime = takenDoses.filter { ($0.delayMinutes ?? 0) <= Double(policy.overdueGraceMinutes) }.count
            let snoozes = doses.reduce(0) { $0 + $1.snoozeCount }
            metrics.append(.init(title: "جرعات الشهر", value: "\(total)"))
            if let onTimeRate = rate(onTime, total) { metrics.append(.init(title: "أُخذت في وقتها", value: "\(onTimeRate)٪", isGood: onTimeRate >= 70, key: "onTimeRate", number: Double(onTimeRate))) }
            if total > 0 { metrics.append(.init(title: "تأجيلات لكل جرعة", value: String(format: "%.1f", Double(snoozes) / Double(total)), isGood: Double(snoozes) / Double(total) <= 0.5, key: "snoozePerDose", number: Double(snoozes) / Double(total))) }
            if let missedRate = rate(doses.filter { $0.status == .pending }.count, total) { metrics.append(.init(title: "فائتة بلا تأكيد", value: "\(missedRate)٪", isGood: missedRate <= 15, key: "missedRate", number: Double(missedRate))) }
            if total >= 10, Double(snoozes) / Double(total) > 1 {
                issues.append("التأجيل متكرر جداً؛ التذكير يصل في وقت غير مناسب.")
                if policy.overdueGraceMinutes < 30 {
                    corrections.append(.init(id: "reminders.grace30", title: "توسيع مهلة التأخر إلى ٣٠ دقيقة", rationale: "تقليل تنبيهات «متأخرة» المبكرة للمريض والعائلة.") { $0.overdueGraceMinutes = 30 })
                }
            }
            let lateFollowUps = log.filter { $0.action == "متابعة مبسّطة" }.count
            if lateFollowUps >= 10 && policy.simplifiedFollowUpMinutes.count < 4 {
                corrections.append(.init(id: "reminders.followUp4", title: "إضافة متابعة رابعة بعد ٤٥ دقيقة", rationale: "الجرعات في الوضع المبسّط تحتاج تذكيراً إضافياً.") { $0.simplifiedFollowUpMinutes = [10, 20, 30, 45] })
            }
            if total >= 5 { score = rate(onTime, total) }

        case .safeZone:
            let events = input.zoneEvents.filter { $0.date >= start }
            let emergencies = events.filter { $0.kind == .emergency }.count
            let accompanied = events.filter { $0.kind == .accompanied }.count
            let cautions = events.filter { $0.kind == .caution }.count
            metrics.append(.init(title: "أحداث الشهر", value: "\(events.count)"))
            metrics.append(.init(title: "طوارئ", value: "\(emergencies)", isGood: emergencies <= 2, key: "emergencies", number: Double(emergencies)))
            metrics.append(.init(title: "خروج برفقة (إنذار مكبوت)", value: "\(accompanied)"))
            metrics.append(.init(title: "حذر", value: "\(cautions)"))
            if emergencies >= 4 {
                issues.append("طوارئ متكررة؛ قد يكون النطاق الأحمر ضيقاً على روتين المريض (مسجد، بقالة قريبة).")
            }
            if events.count >= 3 { score = max(40, 100 - emergencies * 15) }

        case .familyCoordinator:
            let month = input.careEvents.filter { $0.date >= start }
            let help = month.filter { $0.kind == .helpRequest }.count
            let claims = month.filter { $0.kind == .appointmentClaim }.count
            let proofs = month.filter { $0.kind == .photoProof }.count
            let notes = month.filter { $0.kind == .note }.count
            let plans = month.filter { $0.kind == .familyPlan }.count
            let upcoming = input.appointments.filter { $0.time > input.now }
            let claimedIDs = Set(month.filter { $0.kind == .appointmentClaim }.compactMap(\.itemID))
            let unclaimed = upcoming.filter { !claimedIDs.contains($0.id) && $0.time < input.now.addingTimeInterval(7 * 86400) }
            metrics.append(.init(title: "أحداث العائلة", value: "\(month.count)"))
            metrics.append(.init(title: "طلبات عون", value: "\(help)", isGood: help <= 3, key: "helpRequests", number: Double(help)))
            metrics.append(.init(title: "مواعيد الأسبوع بلا مرافق", value: "\(unclaimed.count)", isGood: unclaimed.isEmpty, key: "unclaimedAppointments", number: Double(unclaimed.count)))
            metrics.append(.init(title: "مرافقات معلنة", value: "\(claims)"))
            metrics.append(.init(title: "توثيقات بالصورة", value: "\(proofs)"))
            metrics.append(.init(title: "ملاحظات للطبيب", value: "\(notes)"))
            metrics.append(.init(title: "خطط يومية", value: "\(plans)"))
            if !unclaimed.isEmpty { issues.append("\(unclaimed.count) موعد خلال الأسبوع بلا مرافق معلن: \(unclaimed.prefix(2).map(\.title).joined(separator: "، ")).") }
            if help >= 4 { issues.append("طلبات العون متكررة؛ قد يحتاج المريض زيارات أكثر أو خطة يومية واضحة.") }
            if month.count >= 5 { score = max(50, 100 - unclaimed.count * 10 - max(0, help - 3) * 10) }

        case .doctorReport:
            let exports = log.filter { $0.action == "تصدير PDF" }.count
            let views = log.filter { $0.action == "عرض التقرير" }.count
            let nextAppointment = input.appointments.filter { $0.time > input.now }.min { $0.time < $1.time }
            metrics.append(.init(title: "مرات العرض", value: "\(views)"))
            metrics.append(.init(title: "ملفات PDF", value: "\(exports)"))
            if let nextAppointment {
                let days = calendar.dateComponents([.day], from: input.now, to: nextAppointment.time).day ?? 0
                metrics.append(.init(title: "الموعد القادم", value: days == 0 ? "اليوم" : "بعد \(days) يوم"))
            }
            let notes = input.careEvents.filter { $0.kind == .note && $0.date >= start }.count
            let checkIns = input.doseCheckIns.filter { $0.date >= start }.count
            metrics.append(.init(title: "مدخلات الشهر (ملاحظات + متابعات)", value: "\(notes + checkIns)", isGood: notes + checkIns >= 4, key: "monthlyInputs", number: Double(notes + checkIns)))
            if notes + checkIns < 4 { issues.append("مدخلات قليلة هذا الشهر؛ التقرير سيكون فقيراً. شجّع العائلة على الملاحظات الصوتية.") }
            if views + exports > 0 || notes + checkIns > 0 { score = min(100, 60 + min(40, (notes + checkIns) * 5)) }

        case .hydration:
            let logged = log.filter { $0.action == "تسجيل ماء" }.count
            metrics.append(.init(title: "أكواب مسجّلة (٣٠ يوماً)", value: "\(logged)", isGood: logged >= 30, key: "cupsLogged", number: Double(logged)))
            if logged > 0 { score = min(100, 50 + logged * 2) }

        case .medicationResponse:
            let report = MedicationResponseAgent.analyze(
                home: input.home, doseCheckIns: input.doseCheckIns, dailyCheckIns: input.dailyCheckIns,
                profile: input.profile, minimumCheckIns: policy.responseMinCheckIns, now: input.now, periodDays: 30
            )
            let evaluations = log.filter { $0.action == "تقييم بعد الجرعة" }
            let doctorFlags = Set(log.filter { $0.action == "تصعيد للطبيب" }.compactMap(\.detail)).count
            let caregiverNotes = log.filter { $0.action == "تنبيه العائلة" }.count
            metrics.append(.init(title: "متابعات الشهر", value: "\(report.checkIns)"))
            metrics.append(.init(title: "تقييمات فورية", value: "\(evaluations.count)"))
            if let coverage = report.coverage {
                let percent = Int((coverage * 100).rounded())
                metrics.append(.init(title: "الجرعات التي سُجّل شعور بعدها", value: "\(percent)٪", isGood: percent >= 30, key: "coverage", number: Double(percent)))
            }
            if let negativeRate = report.negativeRate {
                let percent = Int((negativeRate * 100).rounded())
                metrics.append(.init(title: "شعور غير مريح", value: "\(percent)٪", isGood: percent <= 40, key: "negativeRate", number: Double(percent)))
            }
            metrics.append(.init(title: "أدوية تستدعي الطبيب", value: "\(doctorFlags)", isGood: doctorFlags <= 2, key: "doctorFlags", number: Double(doctorFlags)))
            metrics.append(.init(title: "ملاحظات للعائلة", value: "\(caregiverNotes)"))
            metrics.append(.init(title: "الحكم العام", value: report.overall.title, isGood: report.overall != .review))
            for drug in report.flagged.prefix(3) { issues.append("\(drug.name): \(drug.summary)") }
            if let coverage = report.coverage, coverage < 0.3 {
                issues.append("المتابعات بعد الجرعة قليلة؛ التقييم يعتمد على عيّنة صغيرة. شجّع المريض على اللمسة بعد الإشعار.")
            }
            // أحكام كثيرة من عيّنات صغيرة: رفع الحد الأدنى للمتابعات يقلل الإنذارات الكاذبة.
            let smallSampleFlags = report.flagged.filter { $0.checkIns < 5 }.count
            if smallSampleFlags >= 3, policy.responseMinCheckIns < 5 {
                issues.append("\(smallSampleFlags) أدوية حُكم عليها من أقل من ٥ متابعات.")
                corrections.append(.init(id: "response.min5", title: "رفع الحد الأدنى للمتابعات إلى ٥", rationale: "تقليل الأحكام المتسرعة من عيّنات صغيرة.") { $0.responseMinCheckIns = 5 })
            } else if policy.responseMinCheckIns > 3, report.checkIns >= 20, report.flagged.isEmpty {
                corrections.append(.init(id: "response.min3", title: "إعادة الحد الأدنى للمتابعات إلى ٣", rationale: "البيانات كافية الآن والإنذارات الكاذبة توقفت.") { $0.responseMinCheckIns = 3 })
            }
            if report.checkIns >= 3 {
                var value = 100 - Int(((report.negativeRate ?? 0) * 60).rounded()) - doctorFlags * 10
                if let coverage = report.coverage, coverage < 0.3 { value -= 15 }
                score = max(30, min(100, value))
            }

        case .notifications:
            let agent = NotificationAgent.shared
            let usage = agent.signals(now: input.now)
            let currentPlan = agent.plan
            let response = agent.responseRate(items: input.home.items, now: input.now, days: 14)
            let missedRate = rate(doses.filter { $0.status == .pending }.count, doses.count)
            if let currentPlan { metrics.append(.init(title: "الوضع الحالي", value: currentPlan.mode.title)) }
            if let response { metrics.append(.init(title: "استجابة خلال ٣٠ دقيقة", value: "\(response)٪", isGood: response >= 60, key: "responseRate", number: Double(response))) }
            if let median = usage.medianResponseMinutes { metrics.append(.init(title: "وسيط زمن الاستجابة", value: "\(median) د")) }
            metrics.append(.init(title: "غير عاجل يومياً", value: usage.nonUrgentPerDay.formatted(.number.precision(.fractionLength(1))), isGood: usage.nonUrgentPerDay <= 6, key: "nonUrgentPerDay", number: usage.nonUrgentPerDay))
            metrics.append(.init(title: "وصل في ساعات الهدوء", value: "\(usage.quietHourDeliveries)", isGood: usage.quietHourDeliveries == 0, key: "quietHourDeliveries", number: Double(usage.quietHourDeliveries)))
            metrics.append(.init(title: "جُمّع في الملخص (٣٠ يوماً)", value: "\(usage.digestedCount)"))
            if let missedRate { metrics.append(.init(title: "فائتة بلا تأكيد", value: "\(missedRate)٪", isGood: missedRate <= 15, key: "missedRate", number: Double(missedRate))) }
            metrics.append(.init(title: "فتح التطبيق (٧ أيام)", value: "\(usage.opensLast7Days)"))
            if let response, response < 40, doses.count >= 10 {
                issues.append("الاستجابة لإشعارات الجرعات ضعيفة؛ الإشعارات كثيرة أو تصل في وقت غير مناسب.")
                if policy.notificationsDailyCap > 5 {
                    corrections.append(.init(id: "notifications.cap5", title: "خفض سقف غير العاجل إلى ٥ يومياً", rationale: "تقليل الضجيج حتى تبرز تذكيرات الجرعات.") { $0.notificationsDailyCap = 5 })
                }
            }
            if usage.quietHourDeliveries > 0, !policy.notificationsQuietHours {
                issues.append("وصلت إشعارات غير عاجلة ليلاً.")
                corrections.append(.init(id: "notifications.quiet", title: "تفعيل ساعات الهدوء", rationale: "غير العاجل يُؤجَّل إلى الصباح.") { $0.notificationsQuietHours = true })
            }
            if let missedRate, missedRate >= 30, doses.count >= 10, currentPlan?.mode == .caregiverLed, policy.notificationsMaxFollowUps < 5 {
                issues.append("التفويت مرتفع رغم المتابعات؛ يمكن زيادة عدد المتابعات بعد الجرعة.")
                corrections.append(.init(id: "notifications.followUps5", title: "رفع حد المتابعات إلى ٥", rationale: "متابعة أطول لمريض الوضع المبسّط حتى يُؤكَّد التناول.") {
                    $0.notificationsMaxFollowUps = 5
                    $0.simplifiedFollowUpMinutes = [10, 20, 30, 45, 60]
                })
            }
            if let inactive = usage.inactiveHours, inactive >= 24, policy.notificationsInactiveEscalationHours > 12 {
                corrections.append(.init(id: "notifications.escalate12", title: "تصعيد للعائلة بعد ١٢ ساعة خمول", rationale: "المستخدم يغيب عن التطبيق طويلاً.") { $0.notificationsInactiveEscalationHours = 12 })
            }
            if let response, doses.count >= 5 {
                score = max(20, min(100, response + (usage.quietHourDeliveries == 0 ? 10 : -10) - (usage.nonUrgentPerDay > 6 ? 15 : 0)))
            }

        case .appHealth:
            let health = AppHealthService.shared.summary(now: input.now)
            metrics.append(.init(title: "أعطال الشهر", value: "\(health.total)"))
            metrics.append(.init(title: "مفتوحة", value: "\(health.open)", isGood: health.open <= 3))
            metrics.append(.init(title: "انهيارات", value: "\(health.crashes)", isGood: health.crashes == 0, key: "crashes", number: Double(health.crashes)))
            metrics.append(.init(title: "حرجة مفتوحة", value: "\(health.critical)", isGood: health.critical == 0, key: "openCritical", number: Double(health.critical)))
            if let reportedShare = rate(health.reported, health.total) {
                metrics.append(.init(title: "رُفعت إلى المطور", value: "\(reportedShare)٪", isGood: reportedShare >= 90, key: "reportedShare", number: Double(reportedShare)))
            }
            metrics.append(.init(title: "أُصلحت", value: "\(health.fixed)"))
            if health.crashes > 0 { issues.append("\(health.crashes) انهيار خلال الشهر؛ راجع سجل المطور وعالج العطل الحرج قبل التحديث التالي.") }
            if health.high > 0 { issues.append("\(health.high) أعطال مرتفعة الخطورة مفتوحة.") }
            if health.total > 0 { score = max(20, 100 - health.crashes * 25 - health.critical * 20 - health.high * 10 - max(0, health.open - 3) * 5) }
        }

        return AgentReview(agent: agent, score: score, metrics: metrics, issues: issues, corrections: corrections.filter { appliedCorrections[$0.id] == nil }, activityCount: log.count)
    }
}
