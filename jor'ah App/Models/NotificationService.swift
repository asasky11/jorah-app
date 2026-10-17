import Foundation
import UserNotifications

/// ما نحتاجه من استجابة الإشعار لتنفيذها على الخيط الرئيسي: معرّف الطلب والزر المضغوط.
struct NotificationResponseInfo: Sendable, Equatable {
    let requestIdentifier: String
    let actionIdentifier: String
    let categoryIdentifier: String
}

/// ما يحتاجه التطبيق من إشعار عُرض وهو في المقدمة، لقراءته بصوت مسموع.
struct ForegroundNotificationInfo: Sendable, Equatable {
    let requestIdentifier: String
    let title: String
    let body: String
    let categoryIdentifier: String
    let threadIdentifier: String
}

/// خدمة الإشعارات المحلية: طلب الإذن، إرسال إشعار فوري، جدولة إشعار يومي، وعرض الإشعارات والتطبيق في المقدمة،
/// واستقبال استجابات المستخدم (أزرار شاشة القفل) وتمريرها إلى من يعالجها.
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()

    /// النغمة المختارة في الإعدادات؛ يضبطها جذر التطبيق وتُستخدم لكل الإشعارات المحلية.
    var preferredTone: NotificationTone = .gentleBell

    /// يُستدعى عندما يُعرض إشعار والتطبيق في المقدمة، ليُقرأ بصوت مسموع عند الحاجة.
    var onForegroundNotification: ((ForegroundNotificationInfo) -> Void)?

    /// معالج الاستجابات؛ تُخزَّن الاستجابات التي تصل قبل تعيينه (عند الإقلاع من إشعار) وتُسلَّم فور تعيينه.
    var onResponse: ((NotificationResponseInfo) -> Void)? {
        didSet { flushBufferedResponses() }
    }
    private var bufferedResponses: [NotificationResponseInfo] = []

    /// صوت الإشعار للنغمة المختارة: ملف النغمة إن كان في الحزمة، وإلا صوت النظام الافتراضي.
    ///
    /// لا يُستخدم الصوت الحرج (`defaultCritical`) لأنه يتطلب استحقاق «التنبيهات الحرجة» الذي تمنحه Apple
    /// بطلب خاص؛ وبدونه يُسقط النظام الصوت كلياً فيصل الإشعار صامتاً.
    nonisolated static func sound(for tone: NotificationTone) -> UNNotificationSound {
        guard let name = tone.soundFileName, Bundle.main.url(forResource: name, withExtension: nil) != nil else {
            return .default
        }
        return UNNotificationSound(named: UNNotificationSoundName(name))
    }

    private override init() {
        super.init()
        center.delegate = self
    }

    /// يطلب إذن الإشعارات عند الحاجة ويعيد ما إذا كان مسموحاً.
    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        default:
            return false
        }
    }

    /// إشعار فوري بمعرّف ثابت (الإشعار الجديد بالمعرّف نفسه يستبدل السابق).
    func post(id: String, title: String, body: String, level: UNNotificationInterruptionLevel = .active, thread: String = "assistant") {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = Self.sound(for: preferredTone)
        content.interruptionLevel = level
        content.threadIdentifier = thread
        content.attachAppLogo()
        let request = UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
        center.add(request)
    }

    /// إشعار مجدول بعد مهلة زمنية حرة (بدل الثانية الواحدة الثابتة في `post`)، بفئة أفعال اختيارية.
    /// يُستخدم لمتابعة ما بعد الجرعة (سؤال الساعتين)؛ معرّف الجرعة يُحمَّل داخل `id` نفسه كما تفعل أزرار التذكير.
    func schedule(id: String, after delay: TimeInterval, title: String, body: String, category: String? = nil, thread: String = "assistant") {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = Self.sound(for: preferredTone)
        content.threadIdentifier = thread
        if let category { content.categoryIdentifier = category }
        content.attachAppLogo()
        let request = UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(delay, 1), repeats: false))
        center.add(request)
    }

    /// إشعار يومي متكرر في وقت محدد؛ استدعاؤه مجدداً يحدّث نصه.
    func scheduleDaily(id: String, hour: Int, minute: Int, title: String, body: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = Self.sound(for: preferredTone)
        content.threadIdentifier = "assistant"
        content.attachAppLogo()
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let request = UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: true))
        center.add(request)
    }

    func cancel(id: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// تظهر الإشعارات كشريط مع صوتها حتى والتطبيق مفتوح، ويُبلَّغ جذر التطبيق ليقرأها بصوت مسموع عند الحاجة.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let content = notification.request.content
        let info = ForegroundNotificationInfo(
            requestIdentifier: notification.request.identifier,
            title: content.title,
            body: content.body,
            categoryIdentifier: content.categoryIdentifier,
            threadIdentifier: content.threadIdentifier
        )
        await MainActor.run { self.onForegroundNotification?(info) }
        return [.banner, .sound, .list]
    }

    /// يستخرج البيانات المطلوبة من الاستجابة ثم يسلّمها على الخيط الرئيسي.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let info = NotificationResponseInfo(
            requestIdentifier: response.notification.request.identifier,
            actionIdentifier: response.actionIdentifier,
            categoryIdentifier: response.notification.request.content.categoryIdentifier
        )
        Task { @MainActor in
            self.deliver(info)
            completionHandler()
        }
    }

    private func deliver(_ info: NotificationResponseInfo) {
        if let onResponse {
            onResponse(info)
        } else {
            bufferedResponses.append(info)
        }
    }

    private func flushBufferedResponses() {
        guard let onResponse, !bufferedResponses.isEmpty else { return }
        let pending = bufferedResponses
        bufferedResponses.removeAll()
        pending.forEach(onResponse)
    }
}
