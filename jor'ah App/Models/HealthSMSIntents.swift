import Foundation
import AppIntents

/// يستقبل نص رسالة صحية (من وصفتي أو موعدي أو صحتي) عبر أتمتة تطبيق الاختصارات، ويحلّلها ويضيفها
/// في تطبيق جرعة دون أن يفتح المستخدم التطبيق أو يلمس هاتفه. يُستدعى هذا الإجراء من أتمتة شخصية
/// («عند استلام رسالة») يضبطها المستخدم مرة واحدة في تطبيق الاختصارات.
struct LogHealthSMSIntent: AppIntent {
    static var title: LocalizedStringResource = "تسجيل رسالة صحية في جرعة"
    static var description = IntentDescription("يحلّل نص رسالة من وصفتي أو موعدي أو صحتي، ويضيف الموعد أو تذكير إعادة الصرف تلقائياً في تطبيق جرعة.")
    /// يعمل بالكامل في الخلفية دون فتح التطبيق أو إحضاره للواجهة؛ ضروري لتعمل أتمتة «عند استلام رسالة»
    /// بصمت دون مقاطعة المستخدم، وهذا على الأرجح ما يمنع نظام الاختصارات من عرض خيار التشغيل الصامت
    /// إن غاب هذا الإعداد (الإجراء الافتراضي يفترض حاجته لواجهة فيطلب تأكيداً).
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }

    @Parameter(title: "نص الرسالة")
    var smsText: String

    static var parameterSummary: some ParameterSummary {
        Summary("تحليل نص الرسالة: \(\.$smsText)")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        if let appointment = await MOHAppointmentSMSParser.parse(smsText) {
            await HealthSMSIntentHandler.saveAppointment(appointment)
            return .result(dialog: "أُضيف موعدك (\(appointment.specialty)) إلى تطبيق جرعة.")
        }
        if let notice = await WasfatySMSParser.parseRefillNotice(smsText) {
            await HealthSMSIntentHandler.notifyRefill(notice)
            return .result(dialog: "تم تسجيل تذكير إعادة صرف الوصفة في تطبيق جرعة.")
        }
        return .result(dialog: "لم يتعرّف جرعة على نوع هذه الرسالة.")
    }
}

/// منطق الحفظ والتنبيه المشترك؛ مفصول عن الـ AppIntent ليبقى قابلاً للاستدعاء والفحص مباشرة.
enum HealthSMSIntentHandler {
    /// يضيف الموعد مباشرة إلى المخزن الملفّي (لا إلى HomeModel حيّ، فالتطبيق قد لا يكون مفتوحاً)،
    /// وينبّه المستخدم فوراً؛ تُعاد مزامنة إشعارات التذكير المعتادة تلقائياً عند فتح التطبيق لاحقاً.
    static func saveAppointment(_ parsed: MOHAppointmentSMSParser.ParsedAppointment, store: ReminderStore = .default) {
        var contents = store.load() ?? ReminderStore.Contents(items: [], medications: [], updatedAt: .now)
        let notes = parsed.attachedURL.map { "رابط من الرسالة: \($0.absoluteString)" }
        let item = ReminderItem(
            title: "موعد \(parsed.specialty)",
            detail: "",
            time: parsed.date,
            type: .appointment,
            location: parsed.location,
            notes: notes,
            reminderLeadTime: 2 * 60 * 60
        )
        contents.items.append(item)
        contents.updatedAt = .now
        store.saveAndWait(contents)

        let whenText = parsed.date.formatted(.dateTime.day().month(.wide).hour().minute().locale(Locale(identifier: "ar")))
        NotificationService.shared.post(
            id: "healthSMS.appointment.\(item.id.uuidString)",
            title: "أُضيف موعد جديد تلقائياً",
            body: "\(item.title) — \(whenText)",
            thread: "appointments"
        )
    }

    /// ينبّه فقط؛ لا يُحفظ شيء دائم ولا يُربط بدواء معيّن (كما تقرر عند بناء هذه الميزة).
    static func notifyRefill(_ notice: WasfatySMSParser.RefillNotice) {
        let suffix = notice.referenceCode.map { " (الرمز: \($0))" } ?? ""
        NotificationService.shared.post(
            id: "healthSMS.refill.\(notice.referenceCode ?? UUID().uuidString)",
            title: "تذكير إعادة صرف",
            body: "لديك وصفة تحتاج إعادة صرف\(suffix).",
            thread: "medications"
        )
    }
}
