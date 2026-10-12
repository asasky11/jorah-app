import Foundation
import UserNotifications

/// خدمة الإشعارات المحلية: طلب الإذن، إرسال إشعار فوري، جدولة إشعار يومي، وعرض الإشعارات والتطبيق في المقدمة.
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()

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
        content.sound = .default
        content.interruptionLevel = level
        content.threadIdentifier = thread
        let request = UNNotificationRequest(identifier: id, content: content, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false))
        center.add(request)
    }

    /// إشعار يومي متكرر في وقت محدد؛ استدعاؤه مجدداً يحدّث نصه.
    func scheduleDaily(id: String, hour: Int, minute: Int, title: String, body: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "assistant"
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

    /// تظهر إشعارات المساعد كشريط حتى والتطبيق مفتوح.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }
}
