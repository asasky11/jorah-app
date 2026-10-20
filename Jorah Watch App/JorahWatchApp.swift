import SwiftUI
import UserNotifications
import WatchKit

/// تطبيق «جرعة» على Apple Watch: الجرعة التالية وتأكيدها، وأزرار تذكيرات الدواء على الساعة.
@main
struct JorahWatchApp: App {
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            DoseListView(store: .shared)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
        }
    }
}

/// يفعّل جلسة الآيفون ويستقبل أزرار إشعارات الدواء الظاهرة على الساعة.
final class WatchAppDelegate: NSObject, WKApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching() {
        WatchStore.shared.activate()
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        registerCategories(on: center)
    }

    /// فئة إشعار الدواء بأزرارها نفسها في الآيفون (المعرّفات مطابقة لـ `ReminderScheduler`)،
    /// فتظهر الأزرار على الساعة حين يصلها تذكير الآيفون وهو مقفل.
    private func registerCategories(on center: UNUserNotificationCenter) {
        let taken = UNNotificationAction(identifier: WatchSync.takenAction, title: "أخذت الدواء", options: [])
        let snooze = UNNotificationAction(identifier: WatchSync.snoozeAction, title: "تأجيل ١٥ دقيقة", options: [])
        let snoozeHour = UNNotificationAction(identifier: WatchSync.snoozeHourAction, title: "تأجيل ساعة", options: [])
        let skip = UNNotificationAction(identifier: WatchSync.skipAction, title: "تخطّي هذه الجرعة", options: [.destructive])
        let medication = UNNotificationCategory(
            identifier: WatchSync.medicationCategory,
            actions: [taken, snooze, snoozeHour, skip],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([medication])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let identifier = response.notification.request.identifier
        let action = response.actionIdentifier
        guard let doseID = WatchSync.doseID(fromNotificationIdentifier: identifier) else { return }
        await MainActor.run {
            let store = WatchStore.shared
            switch action {
            case WatchSync.takenAction: store.perform(.taken, doseID: doseID)
            case WatchSync.snoozeAction: store.perform(.snooze, doseID: doseID, minutes: 15)
            case WatchSync.snoozeHourAction: store.perform(.snooze, doseID: doseID, minutes: 60)
            case WatchSync.skipAction: store.perform(.skip, doseID: doseID)
            default: break
            }
        }
    }
}
