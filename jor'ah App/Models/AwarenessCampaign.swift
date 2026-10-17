import Foundation
import SwiftUI
import UserNotifications

/// مناسبة توعوية صحية سنوية (شهر سرطان الثدي، اليوم العالمي للسكري…) بثيمها اللوني ورسالتها.
struct AwarenessCampaign: Identifiable, Equatable {
    /// يوم في السنة بالشهر واليوم.
    struct DayOfYear: Equatable {
        let month: Int
        let day: Int
    }

    let id: String
    let title: String
    /// جملة الإعلان القصيرة.
    let headline: String
    /// شرح من جملتين أو ثلاث.
    let message: String
    /// خطوة عملية واحدة يستطيع المستخدم فعلها.
    let tip: String
    /// نوع الفحص المقترح إن وُجد، يُستخدم في زر «أضف موعد فحص».
    let suggestedCheckup: String?
    let symbolName: String
    let accentHex: UInt32
    let secondaryHex: UInt32
    let start: DayOfYear
    let end: DayOfYear
    let learnMoreURL: URL?

    var accent: Color { Color(hex: accentHex) }
    var secondary: Color { Color(hex: secondaryHex) }

    /// هل المناسبة قائمة في هذا التاريخ؟ (الفترة ضمن السنة نفسها دون عبور رأس السنة).
    func isActive(on date: Date, calendar: Calendar = .current) -> Bool {
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        let current = month * 100 + day
        return current >= start.month * 100 + start.day && current <= end.month * 100 + end.day
    }

    /// تاريخ بداية المناسبة في سنة محددة.
    func startDate(inYearOf date: Date, calendar: Calendar = .current) -> Date? {
        var components = calendar.dateComponents([.year], from: date)
        components.month = start.month
        components.day = start.day
        components.hour = 9
        return calendar.date(from: components)
    }

    /// مفتاح فريد للمناسبة في سنة معيّنة، لتذكّر ما أُعلن أو أُخفي.
    func yearKey(for date: Date = .now, calendar: Calendar = .current) -> String {
        "\(id)-\(calendar.component(.year, from: date))"
    }

    // MARK: - القائمة

    static let all: [AwarenessCampaign] = [
        AwarenessCampaign(
            id: "kidney",
            title: "اليوم العالمي للكلى",
            headline: "كليتاك تعملان بصمت؛ افحصهما قبل أن تشتكيا.",
            message: "يُحتفى باليوم العالمي للكلى في الخميس الثاني من مارس. مرضى السكري والضغط هم الأكثر عرضة لأمراض الكلى، وفحص بسيط للدم والبول يكشفها مبكراً.",
            tip: "اشرب الماء بانتظام وتجنّب مسكّنات الالتهاب دون استشارة.",
            suggestedCheckup: "فحص وظائف الكلى",
            symbolName: "cross.vial.fill",
            accentHex: 0xD97B29,
            secondaryHex: 0xF2B36B,
            start: DayOfYear(month: 3, day: 1),
            end: DayOfYear(month: 3, day: 14),
            learnMoreURL: URL(string: "https://www.worldkidneyday.org")
        ),
        AwarenessCampaign(
            id: "hypertension",
            title: "اليوم العالمي لارتفاع ضغط الدم",
            headline: "اعرف أرقامك: قِس ضغطك اليوم.",
            message: "يصادف ١٧ مايو اليوم العالمي لارتفاع ضغط الدم. نصف المصابين لا يعرفون أنهم مصابون، والقياس المنتظم هو أول خطوات الحماية للقلب والكلى والدماغ.",
            tip: "قلّل الملح، وقِس ضغطك في وقت ثابت وسجّله.",
            suggestedCheckup: "قياس ضغط الدم",
            symbolName: "waveform.path.ecg",
            accentHex: 0xC8102E,
            secondaryHex: 0xE8637A,
            start: DayOfYear(month: 5, day: 10),
            end: DayOfYear(month: 5, day: 17),
            learnMoreURL: URL(string: "https://www.who.int/ar/news-room/fact-sheets/detail/hypertension")
        ),
        AwarenessCampaign(
            id: "alzheimer",
            title: "الشهر العالمي للزهايمر",
            headline: "تذكّرهم كما كانوا يتذكروننا.",
            message: "سبتمبر هو الشهر العالمي للتوعية بالزهايمر، و٢١ سبتمبر يومه العالمي. التشخيص المبكر والروتين الثابت والتذكير المنتظم بالدواء يحافظون على جودة حياة المريض وأسرته.",
            tip: "فعّل الوضع المبسّط لمن يحتاجه، واربط حسابه بشريك رعاية.",
            suggestedCheckup: "تقييم الذاكرة",
            symbolName: "brain.head.profile",
            accentHex: 0x7B3F9E,
            secondaryHex: 0xB388D1,
            start: DayOfYear(month: 9, day: 1),
            end: DayOfYear(month: 9, day: 21),
            learnMoreURL: URL(string: "https://www.alzint.org/world-alzheimers-month/")
        ),
        AwarenessCampaign(
            id: "heart",
            title: "اليوم العالمي للقلب",
            headline: "قلبك يستحق ٣٠ دقيقة مشي يومياً.",
            message: "يصادف ٢٩ سبتمبر اليوم العالمي للقلب. أمراض القلب هي السبب الأول للوفاة عالمياً، ومعظمها يمكن تجنبه بالتزام الدواء والحركة والإقلاع عن التدخين.",
            tip: "لا تؤخر جرعة أدوية القلب، وامشِ نصف ساعة يومياً.",
            suggestedCheckup: "فحص القلب والكوليسترول",
            symbolName: "heart.fill",
            accentHex: 0xE63946,
            secondaryHex: 0xF28B94,
            start: DayOfYear(month: 9, day: 22),
            end: DayOfYear(month: 9, day: 30),
            learnMoreURL: URL(string: "https://world-heart-federation.org/world-heart-day/")
        ),
        AwarenessCampaign(
            id: "breastCancer",
            title: "شهر التوعية بسرطان الثدي",
            headline: "الكشف المبكر ينقذ الحياة.",
            message: "أكتوبر هو الشهر الوردي للتوعية بسرطان الثدي. اكتشافه في مراحله الأولى يرفع نسب الشفاء إلى أكثر من ٩٠٪، والفحص الذاتي الشهري وتصوير الماموغرام بعد الأربعين هما مفتاح ذلك.",
            tip: "خصصي يوماً ثابتاً كل شهر للفحص الذاتي، وذكّري من تحبين.",
            suggestedCheckup: "تصوير الماموغرام",
            symbolName: "heart.text.square.fill",
            accentHex: 0xE75480,
            secondaryHex: 0xF7A8C4,
            start: DayOfYear(month: 10, day: 1),
            end: DayOfYear(month: 10, day: 31),
            learnMoreURL: URL(string: "https://www.who.int/ar/news-room/fact-sheets/detail/breast-cancer")
        ),
        AwarenessCampaign(
            id: "diabetes",
            title: "اليوم العالمي للسكري",
            headline: "الدائرة الزرقاء: معاً نواجه السكري.",
            message: "يصادف ١٤ نوفمبر اليوم العالمي للسكري. الالتزام بمواعيد الجرعات وفحص السكر المنتظم يقيان من مضاعفات العين والكلى والأعصاب، ونصف المصابين لم يُشخَّصوا بعد.",
            tip: "افحص السكر التراكمي كل ٣ أشهر، ولا تتخطّ جرعة.",
            suggestedCheckup: "فحص السكر التراكمي",
            symbolName: "drop.circle.fill",
            accentHex: 0x0072CE,
            secondaryHex: 0x6FB1E8,
            start: DayOfYear(month: 11, day: 1),
            end: DayOfYear(month: 11, day: 14),
            learnMoreURL: URL(string: "https://worlddiabetesday.org")
        ),
    ]

    /// المناسبة القائمة اليوم إن وُجدت.
    static func active(on date: Date = .now, calendar: Calendar = .current) -> AwarenessCampaign? {
        all.first { $0.isActive(on: date, calendar: calendar) }
    }

    // MARK: - إشعار بداية المناسبة

    private static let notificationPrefix = "campaign."

    /// يجدول إشعاراً سنوياً متكرراً الساعة ٩ صباح أول يوم لكل مناسبة، أو يزيلها كلها عند إيقاف الميزة.
    static func scheduleAnnouncements(enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: all.map { notificationPrefix + $0.id })
        guard enabled else { return }
        for campaign in all {
            let content = UNMutableNotificationContent()
            content.title = campaign.title
            content.body = "\(campaign.headline) \(campaign.tip)"
            content.sound = .default
            content.threadIdentifier = "campaign"
            content.attachAppLogo()
            var components = DateComponents()
            components.month = campaign.start.month
            components.day = campaign.start.day
            components.hour = 9
            components.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
            center.add(UNNotificationRequest(identifier: notificationPrefix + campaign.id, content: content, trigger: trigger))
        }
    }
}

// MARK: - البيئة

extension EnvironmentValues {
    /// المناسبة التوعوية القائمة؛ تقرؤها الخلفية والبطاقات لتلوين الثيم. لا شيء خارج المناسبات.
    @Entry var activeCampaign: AwarenessCampaign? = nil
}
