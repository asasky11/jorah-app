import Foundation
import UserNotifications
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

/// جسر تطبيق Apple Watch: يرسل جرعات اليوم والغد إلى الساعة، ويستقبل منها «أخذتها / تأجيل / تخطٍّ».
///
/// اللقطة تُرسل كـ application context (آخر نسخة فقط تبقى، وتصل حتى لو كانت الساعة بعيدة)،
/// والإجراءات تصل برسالة فورية أو بـ `transferUserInfo` المؤجل؛ وتُطبَّق مرة واحدة عبر `onAction`.
final class WatchSyncService: NSObject {
    static let shared = WatchSyncService()

    /// يُضبط من `ContentView` لتطبيق الإجراء على `HomeModel`. الإجراءات الواصلة قبل ضبطه
    /// (حين يوقظ النظام التطبيق في الخلفية دون واجهة) تُحفظ على القرص ثم تُسلَّم عند فتحه.
    var onAction: ((WatchDoseAction) -> Void)? {
        didSet { deliverPendingActions() }
    }

    /// نطاق اللقطة: من بداية اليوم إلى ٣٦ ساعة قادمة، بحد أقصى يبقي حجم السياق صغيراً.
    private let horizon: TimeInterval = 36 * 60 * 60
    private let maxDoses = 60

    private var latestSnapshot: WatchSnapshot?
    private var lastSentSnapshot: WatchSnapshot?
    private var handledActionIDs: [UUID] = []

    private let pendingActionsKey = "jorah.watch.pendingActions"
    private var pendingActions: [WatchDoseAction] {
        get {
            guard let data = UserDefaults.standard.data(forKey: pendingActionsKey) else { return [] }
            return (try? WatchSync.decoder.decode([WatchDoseAction].self, from: data)) ?? []
        }
        set {
            if newValue.isEmpty {
                UserDefaults.standard.removeObject(forKey: pendingActionsKey)
            } else if let data = try? WatchSync.encoder.encode(newValue) {
                UserDefaults.standard.set(data, forKey: pendingActionsKey)
            }
        }
    }

    /// يفعّل جلسة الساعة؛ يُستدعى مرة عند الإقلاع.
    func activate() {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        #endif
    }

    /// يبني لقطة الجرعات من الجدول ويرسلها إن تغيّرت.
    func push(items: [ReminderItem], now: Date = .now, calendar: Calendar = .current) {
        let start = calendar.startOfDay(for: now)
        let end = now.addingTimeInterval(horizon)
        let doses = items
            .filter { $0.type == .medication && $0.time >= start && $0.time <= end }
            .sorted { $0.time < $1.time }
            .prefix(maxDoses)
            .map { item in
                WatchDose(
                    id: item.id,
                    title: item.title,
                    detail: item.detail,
                    time: item.time,
                    status: WatchDose.Status(rawValue: item.status.rawValue) ?? .pending,
                    isCritical: item.isCritical
                )
            }
        latestSnapshot = WatchSnapshot(doses: Array(doses), generatedAt: now)
        sendLatestSnapshot()
    }

    private func sendLatestSnapshot(force: Bool = false) {
        #if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let snapshot = latestSnapshot else { return }
        // لا داعي لإعادة الإرسال إن لم تتغير الجرعات (وقت التوليد وحده لا يُحتسب).
        if !force, let last = lastSentSnapshot, last.doses == snapshot.doses { return }
        guard let data = snapshot.encoded() else { return }
        do {
            try session.updateApplicationContext([WatchSync.snapshotKey: data])
            lastSentSnapshot = snapshot
        } catch {
            // الساعة غير متاحة الآن؛ تُعاد المحاولة مع التغيير التالي أو عند تفعيل الجلسة.
        }
        #endif
    }

    private func receive(_ payload: [String: Any]) {
        if payload[WatchSync.requestSnapshotKey] != nil {
            sendLatestSnapshot(force: true)
        }
        guard let data = payload[WatchSync.actionKey] as? Data, let action = WatchDoseAction.decode(data) else { return }
        guard !handledActionIDs.contains(action.id) else { return }
        handledActionIDs.append(action.id)
        if handledActionIDs.count > 100 { handledActionIDs.removeFirst(handledActionIDs.count - 100) }
        pendingActions.append(action)
        if onAction == nil { silenceReminders(for: action) }
        deliverPendingActions()
    }

    /// الواجهة غير موجودة بعد فلن يُعاد بناء الإشعارات الآن: تُلغى تذكيرات الجرعة التي أُخذت أو تُخطّيت
    /// من الساعة حتى لا ترن لاحقاً، وتُبنى الإشعارات من جديد عند فتح التطبيق.
    private func silenceReminders(for action: WatchDoseAction) {
        guard action.kind != .snooze else { return }
        let doseID = action.doseID
        let center = UNUserNotificationCenter.current()
        Task {
            let pending = await center.pendingNotificationRequests().map(\.identifier)
            center.removePendingNotificationRequests(withIdentifiers: pending.filter { WatchSync.doseID(fromNotificationIdentifier: $0) == doseID })
            let delivered = await center.deliveredNotifications().map(\.request.identifier)
            center.removeDeliveredNotifications(withIdentifiers: delivered.filter { WatchSync.doseID(fromNotificationIdentifier: $0) == doseID })
        }
    }

    private func deliverPendingActions() {
        guard let onAction, !pendingActions.isEmpty else { return }
        let actions = pendingActions
        pendingActions.removeAll()
        actions.forEach(onAction)
    }
}

#if canImport(WatchConnectivity)
extension WatchSyncService: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in self.sendLatestSnapshot(force: true) }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// عند تبديل الساعة المقترنة تُعاد الجلسة حتى تتصل بالساعة الجديدة.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    /// تثبيت تطبيق الساعة أو إقرانها يستدعي إرسال اللقطة فوراً.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.sendLatestSnapshot(force: true) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        nonisolated(unsafe) let message = message
        Task { @MainActor in self.receive(message) }
    }

    /// طلب اللقطة من الساعة يُجاب في الرد نفسه، فيصلها الجدول حتى قبل أن يستقر سياق التطبيق.
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        nonisolated(unsafe) let message = message
        nonisolated(unsafe) let replyHandler = replyHandler
        Task { @MainActor in
            self.receive(message)
            if message[WatchSync.requestSnapshotKey] != nil, let data = self.latestSnapshot?.encoded() {
                replyHandler([WatchSync.snapshotKey: data])
            } else {
                replyHandler([:])
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        nonisolated(unsafe) let userInfo = userInfo
        Task { @MainActor in self.receive(userInfo) }
    }
}
#endif
